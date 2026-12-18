package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.BookingTax;
import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.service.ForbiddenException;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.Sql;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/bookings/{bookingId}/inspection-quotations")
public class InspectionQuotationController {
  public record Line(@Valid @NotNull AdditionalWorkController.Item item, @NotBlank @Size(max=40) String unit) {}
  public record Draft(@NotBlank @Size(max=500) String description, @Min(1) @Max(10080) Integer durationMinutes,
      @NotNull @Min(1) @Max(168) Integer validityHours, @PositiveOrZero @Digits(integer=8,fraction=2) BigDecimal discount,
      @NotNull @Size(min=1,max=20) List<@NotNull @Valid Line> items, @Size(max=5) List<String> drafts) {}
  public record Action(@NotNull @Pattern(regexp="SUBMIT|APPROVE|REJECT|WITHDRAW") String action) {}
  record Totals(BigDecimal labour,BigDecimal materials,BigDecimal discount,BigDecimal credit,BigDecimal payable) {}

  private final JdbcTemplate db;
  private final FeatureMedia media;
  private final CurrentUser user;
  private final Sql sql;
  private final NotificationService notify;

  public InspectionQuotationController(JdbcTemplate db,CurrentUser user,Sql sql,NotificationService notify,FeatureMedia media) {
    this.media=media;
    this.db=db;
    this.user=user;
    this.sql=sql;
    this.notify=notify;
  }

  @GetMapping
  @Transactional(readOnly=true)
  public Map<String,Object> list(@PathVariable long bookingId,Authentication actor) {
    var booking=booking(bookingId,false);
    boolean partner=owns(booking,actor,true);
    if (!partner && !owns(booking,actor,false)) throw denied();
    var quotations=db.queryForList("""
      SELECT id,revision,description,duration_minutes,labour,materials,discount,fee_credit,payable,validity_hours,repair_tax,
             expires_at,created_at,submitted_at,decided_at,
             CASE WHEN status='SUBMITTED' AND expires_at<=UTC_TIMESTAMP() THEN 'EXPIRED' ELSE status END status
      FROM inspection_quotations WHERE booking_id=? AND (? OR submitted_at IS NOT NULL) ORDER BY revision DESC
      """,bookingId,partner);
    var items=db.queryForList("""
      SELECT i.* FROM inspection_quotation_items i JOIN inspection_quotations q ON q.id=i.quotation_id
      WHERE q.booking_id=? AND (? OR q.submitted_at IS NOT NULL) ORDER BY q.revision DESC,i.line_no
      """,bookingId,partner);
    var result=new LinkedHashMap<String,Object>();
    result.put("fee",booking.get("original_total"));
    result.put("feePolicy",booking.get("inspection_fee_policy"));
    result.put("bookingStatus",booking.get("status"));
    var evidence = media.listByParent(FeatureMedia.Purpose.QUOTATION,
        quotations.stream().map(row -> ((Number) row.get("id")).longValue()).toList());
    quotations.forEach(row -> row.put("evidence", evidence.getOrDefault(((Number) row.get("id")).longValue(), List.of())));
    result.put("quotations",quotations);
    result.put("items",items);
    return result;
  }

  @PostMapping
  @Transactional
  public Map<String,Object> draft(@PathVariable long bookingId,@Valid @RequestBody Draft draft,Authentication actor) {
    var booking=booking(bookingId,true);
    if (!owns(booking,actor,true)) throw denied();
    requireAtInspection(bookingId,booking);
    int revision=db.queryForObject("SELECT COALESCE(MAX(revision),0)+1 FROM inspection_quotations WHERE booking_id=?",Integer.class,bookingId);
    if (revision>30) throw new IllegalArgumentException("Quotation revision limit reached.");
    if (Boolean.TRUE.equals(booking.get("materials_included")) &&
        draft.items().stream().anyMatch(line -> "MATERIAL".equals(line.item().kind()))) {
      throw new IllegalArgumentException("The booked pricing policy includes materials.");
    }
    BigDecimal original=(BigDecimal)booking.get("original_total");
    BigDecimal eligibleFee=((BigDecimal)booking.get("labour_amount"))
        .subtract((BigDecimal)booking.get("discount_amount")).max(BigDecimal.ZERO);
    var entered=totals(draft.items(),draft.discount(),BigDecimal.ZERO,false);
    var split=BookingTax.split(entered.labour(),entered.materials(),entered.discount(),
        (String)booking.get("tax_mode"),(BigDecimal)booking.get("tax_percent"));
    BigDecimal credit="CREDIT_ON_APPROVAL".equals(booking.get("inspection_fee_policy"))
        ? eligibleFee : BigDecimal.ZERO;
    var repair=BookingTax.inspectionRepair(split,credit,(BigDecimal)booking.get("tax_percent"));
    BigDecimal payable=original.add(repair.payable());
    if (original.add(split.labour()).add(split.travel()).add(repair.tax()).compareTo(new BigDecimal("99999999.99"))>0) {
      throw new IllegalArgumentException("Quotation exceeds the booking amount limit.");
    }
    db.update("""
      UPDATE inspection_quotations SET status='WITHDRAWN',decided_at=UTC_TIMESTAMP(),decided_by=?
      WHERE booking_id=? AND status='DRAFT'
      """,user.id(actor),bookingId);
    long id=sql.insert("""
      INSERT INTO inspection_quotations(booking_id,requested_by,revision,status,description,duration_minutes,
        labour,materials,discount,fee_credit,payable,validity_hours,repair_tax)
      VALUES(?,?,?,'DRAFT',?,?,?,?,?,?,?,?,?)
      """,bookingId,user.id(actor),revision,draft.description().trim(),draft.durationMinutes(),split.labour(),
        split.travel(),split.discount(),repair.credit(),payable,draft.validityHours(),repair.tax());
    String taxMode=(String)booking.get("tax_mode");
    BigDecimal taxRate=(BigDecimal)booking.get("tax_percent");
    BigDecimal labourEntered=BigDecimal.ZERO;
    BigDecimal materialsEntered=BigDecimal.ZERO;
    BigDecimal labourNet=BigDecimal.ZERO;
    BigDecimal materialsNet=BigDecimal.ZERO;
    int lineNo=0;
    for (var line:draft.items()) {
      var item=line.item();
      boolean labour="LABOUR".equals(item.kind());
      if (labour) labourEntered=labourEntered.add(item.amount());
      else materialsEntered=materialsEntered.add(item.amount());
      var cumulative=BookingTax.split(labour ? labourEntered : entered.labour(),materialsEntered,
          BigDecimal.ZERO,taxMode,taxRate);
      BigDecimal net=labour ? cumulative.labour().subtract(labourNet)
          : cumulative.travel().subtract(materialsNet);
      if (labour) labourNet=cumulative.labour();
      else materialsNet=cumulative.travel();
      db.update("""
        INSERT INTO inspection_quotation_items(quotation_id,line_no,kind,description,unit_label,quantity,unit_price,amount,net_amount)
        VALUES(?,?,?,?,?,?,?,?,?)
        """,id,++lineNo,item.kind(),item.description().trim(),line.unit().trim(),item.quantity(),item.unitPrice(),item.amount(),net);
    }
    media.attach(user.id(actor),FeatureMedia.Purpose.QUOTATION,id,draft.drafts()==null?List.of():draft.drafts(),bookingId);
    return Map.of("id",id);
  }

  @PutMapping("/{quotationId}/action")
  @Transactional
  public Map<String,Object> action(@PathVariable long bookingId,@PathVariable long quotationId,
      @Valid @RequestBody Action request,Authentication actor) {
    var booking=booking(bookingId,true);
    String action=request.action();
    boolean partner="SUBMIT".equals(action)||"WITHDRAW".equals(action);
    if (!owns(booking,actor,partner)) throw denied();
    var rows=db.queryForList("""
      SELECT *, CAST(expires_at IS NOT NULL AND expires_at<=UTC_TIMESTAMP() AS UNSIGNED) expired
      FROM inspection_quotations WHERE id=? AND booking_id=? FOR UPDATE
      """,quotationId,bookingId);
    if (rows.isEmpty()) throw denied();
    var quote=rows.getFirst();
    String from=(String)quote.get("status");
    String to=switch(action) {
      case "SUBMIT" -> "SUBMITTED";
      case "APPROVE" -> "APPROVED";
      case "REJECT" -> "REJECTED";
      case "WITHDRAW" -> "WITHDRAWN";
      default -> throw new IllegalArgumentException("Unknown quotation action.");
    };
    if (to.equals(from)) return Map.of("status",to);
    requireAtInspection(bookingId,booking);
    boolean expired=((Number)quote.get("expired")).intValue()!=0;
    long actorId=user.id(actor);
    if ("SUBMIT".equals(action) && "DRAFT".equals(from)) {
      db.update("""
        UPDATE inspection_quotations SET status=IF(expires_at<=UTC_TIMESTAMP(),'EXPIRED','SUPERSEDED'),
          decided_by=?,decided_at=UTC_TIMESTAMP() WHERE booking_id=? AND status='SUBMITTED'
        """,actorId,bookingId);
      db.update("""
        UPDATE inspection_quotations SET status='SUBMITTED',submitted_at=UTC_TIMESTAMP(),
          expires_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL validity_hours HOUR) WHERE id=?
        """,quotationId);
    } else if (("WITHDRAW".equals(action) && "DRAFT".equals(from)) || ("SUBMITTED".equals(from) && !expired)) {
      if ("SUBMIT".equals(action)) throw new IllegalArgumentException("Only draft quotations can be submitted.");
      db.update("UPDATE inspection_quotations SET status=?,decided_by=?,decided_at=UTC_TIMESTAMP() WHERE id=?",to,actorId,quotationId);
      if ("APPROVED".equals(to)) {
        db.update("""
          UPDATE bookings SET total_amount=?,service_amount=service_amount+?,discount_amount=discount_amount+?+?,
            tax_amount=tax_amount+COALESCE(?,0),
            version=version+1 WHERE id=?
          """,quote.get("payable"),quote.get("labour"),quote.get("discount"),quote.get("fee_credit"),quote.get("repair_tax"),bookingId);
      }
    } else {
      throw new IllegalArgumentException("This quotation is no longer available for that action.");
    }
    if (!"DRAFT".equals(from) || "SUBMITTED".equals(to)) {
      notify.bookingEvent(bookingId,"INSPECTION_QUOTE_"+to,"Inspection quotation: "+to.toLowerCase(java.util.Locale.ROOT),
        "Inspection quotation: "+to.toLowerCase(java.util.Locale.ROOT),"Inspection quotation updated.","Inspection quotation");
    }
    return Map.of("status",to);
  }

  private Map<String,Object> booking(long id,boolean lock) {
    var rows=db.queryForList("""
      SELECT b.customer_id,b.status,p.user_id partner_id,s.original_total,s.inspection_fee_policy,s.labour_amount,s.discount_amount,s.tax_mode,s.tax_percent,lp.materials_included
      FROM bookings b JOIN providers p ON p.id=b.provider_id
      JOIN booking_price_snapshots s ON s.booking_id=b.id AND s.pricing_type='INSPECTION_QUOTE'
      LEFT JOIN service_location_price_policies lp ON lp.id=s.location_policy_id
      WHERE b.id=?
      """+(lock?" FOR UPDATE":""),id);
    if (rows.isEmpty()) throw denied();
    return rows.getFirst();
  }

  private boolean owns(Map<String,Object> booking,Authentication actor,boolean partner) {
    return (partner?"PROVIDER":"CUSTOMER").equals(user.actor(actor)) &&
        user.id(actor)==((Number)booking.get(partner?"partner_id":"customer_id")).longValue();
  }

  private void requireAtInspection(long bookingId,Map<String,Object> booking) {
    if (!"ON_THE_WAY".equals(booking.get("status")) ||
        db.queryForList("SELECT id FROM tracking_sessions WHERE booking_id=? AND status='ARRIVED' LIMIT 1",Long.class,bookingId).isEmpty() ||
        !db.queryForList("SELECT id FROM inspection_quotations WHERE booking_id=? AND status='APPROVED' LIMIT 1",Long.class,bookingId).isEmpty()) {
      throw new IllegalArgumentException("Quotation changes require arrival and an inspection awaiting approval.");
    }
  }

  static Totals totals(List<Line> items,BigDecimal discount,BigDecimal fee,boolean creditFee) {
    return totals(items,discount,fee,creditFee ? fee : BigDecimal.ZERO);
  }

  private static Totals totals(List<Line> items,BigDecimal discount,BigDecimal fee,BigDecimal eligibleCredit) {
    BigDecimal labour=BigDecimal.ZERO,materials=BigDecimal.ZERO;
    for (var line:items) {
      if ("LABOUR".equals(line.item().kind())) labour=labour.add(line.item().amount());
      else materials=materials.add(line.item().amount());
    }
    BigDecimal subtotal=labour.add(materials);
    BigDecimal reduction=discount==null?BigDecimal.ZERO:discount;
    if (reduction.compareTo(subtotal)>0) throw new IllegalArgumentException("Discount cannot exceed repair charges.");
    BigDecimal repair=subtotal.subtract(reduction);
    BigDecimal credit=eligibleCredit.min(repair);
    BigDecimal payable=fee.add(repair).subtract(credit);
    var max=new BigDecimal("99999999.99");
    if (subtotal.add(fee).compareTo(max)>0) throw new IllegalArgumentException("Quotation exceeds the booking amount limit.");
    return new Totals(labour,materials,reduction,credit,payable);
  }

  private static ForbiddenException denied() { return new ForbiddenException("Quotation access denied."); }
}
