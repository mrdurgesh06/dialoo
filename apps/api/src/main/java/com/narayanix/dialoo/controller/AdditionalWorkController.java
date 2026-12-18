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
import java.math.RoundingMode;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/bookings/{bookingId}/additional-work")
public class AdditionalWorkController {
  public record Item(@NotNull @Pattern(regexp="LABOUR|MATERIAL") String kind,
      @NotBlank @Size(max=150) String description,
      @NotNull @Positive @Digits(integer=6,fraction=2) BigDecimal quantity,
      @NotNull @Positive @Digits(integer=8,fraction=2) BigDecimal unitPrice) {
    BigDecimal amount() { return quantity.multiply(unitPrice).setScale(2, RoundingMode.HALF_UP); }
  }

  public record Request(@NotNull UUID requestKey, @NotBlank @Size(max=300) String description,
      @NotBlank @Size(max=300) String reason, @Size(max=20) List<@NotNull @Valid Item> items,
      @Min(1) @Max(10080) Integer extraMinutes,
      @Positive @Digits(integer=6,fraction=2) BigDecimal extraQuantity, @Positive @Digits(integer=8,fraction=2) BigDecimal reduction, @Pattern(regexp="SERVICE|TRAVEL") String reductionComponent,
      @Positive @Digits(integer=8,fraction=2) BigDecimal additionalTravel, @Size(max=5) List<String> drafts) {}

  public record Decision(@NotNull Boolean approved) {}

  private static final BigDecimal MAX_TOTAL = new BigDecimal("99999999.99");
  private final JdbcTemplate db;
  private final FeatureMedia media;
  private final Sql sql;
  private final CurrentUser user;
  private final NotificationService notify;

  public AdditionalWorkController(JdbcTemplate db, Sql sql, CurrentUser user, NotificationService notify,FeatureMedia media) {
    this.media=media;
    this.db = db;
    this.sql = sql;
    this.user = user;
    this.notify = notify;
  }

  @GetMapping
  @Transactional(readOnly=true)
  public Map<String, Object> list(@PathVariable long bookingId, Authentication actor) {
    var booking = booking(bookingId, false);
    long actorId = user.id(actor);
    if (actorId != id(booking, "customer_id") && actorId != id(booking, "provider_user_id")) throw forbidden();
    var revisions = db.queryForList("""
      SELECT id,description,reason,status,amount,created_at,decided_at,
        additional_billable_minutes,additional_billable_units,agreed_metered_rate,agreed_metered_unit,proposed_tax_delta,approved_tax_delta,reduction_component
      FROM booking_additional_work WHERE booking_id=? ORDER BY id
      """, bookingId);
    var lines = db.queryForList("""
      SELECT i.work_id,i.line_no,i.kind,i.description,i.quantity,i.unit_price,i.amount,i.net_amount
      FROM booking_additional_work_items i JOIN booking_additional_work w ON w.id=i.work_id
      WHERE w.booking_id=? ORDER BY i.work_id,i.line_no
      """, bookingId);
    var result = new LinkedHashMap<String, Object>();
    var evidence = media.listByParent(FeatureMedia.Purpose.ADDITIONAL_WORK,
        revisions.stream().map(row -> ((Number) row.get("id")).longValue()).toList());
    revisions.forEach(row -> row.put("evidence", evidence.getOrDefault(((Number) row.get("id")).longValue(), List.of())));
    result.put("revisions", revisions);
    result.put("items", lines);
    result.put("originalTotal", booking.get("original_total"));
    result.put("authorizedTotal", booking.get("total_amount"));
    result.put("finalAmount", booking.get("final_amount"));
    result.put("paymentStatus", booking.get("payment_status"));
    result.put("paymentVerification", booking.get("payment_verification"));
    result.put("receipt", db.queryForMap("""
      SELECT b.booking_code, b.completed_at, b.recorded_payment_method, p.business_name AS partner_name,
        CASE WHEN s.pricing_type='INSPECTION_QUOTE' THEN s.unit_rate END AS inspection_fee,
        q.fee_credit AS inspection_fee_credit, q.discount AS quotation_discount, q.repair_tax AS quotation_tax, q.id AS approved_quotation_id,
        CASE WHEN b.status IN ('ACCEPTED','ON_THE_WAY','IN_PROGRESS','COMPLETED') THEN b.contact_name END AS customer_name,
        s.service_name, s.pricing_type, s.unit_rate, s.billable_minutes, s.unit_label,s.billable_units,s.billing_increment_minutes,
        s.labour_amount AS original_labour, s.travel_amount AS original_travel,
        s.discount_amount AS original_discount, s.tax_amount AS original_tax,
        s.tax_mode, s.tax_percent, lp.travel_charge AS travel_limit, i.travel_amount AS invoice_travel, i.tax_amount AS invoice_tax, i.invoice_number, i.labour_amount AS invoice_labour, i.material_amount AS invoice_material
      FROM bookings b JOIN providers p ON p.id=b.provider_id
      LEFT JOIN booking_price_snapshots s ON s.booking_id=b.id
      LEFT JOIN invoices i ON i.booking_id=b.id
      LEFT JOIN service_location_price_policies lp ON lp.id=s.location_policy_id
      LEFT JOIN inspection_quotations q ON q.booking_id=b.id AND q.status='APPROVED' WHERE b.id=?
      """,bookingId));
    result.put("approvedQuotationItems",db.queryForList("""
      SELECT i.* FROM inspection_quotation_items i JOIN inspection_quotations q ON q.id=i.quotation_id
      WHERE q.booking_id=? AND q.status='APPROVED' ORDER BY i.line_no
      """,bookingId));
    return result;
  }

  @PostMapping
  @Transactional
  public Map<String, Object> submit(@PathVariable long bookingId, @Valid @RequestBody Request request, Authentication actor) {
    var booking = booking(bookingId, true);
    long actorId = user.id(actor);
    if (!"PROVIDER".equals(user.actor(actor)) || actorId != id(booking, "provider_user_id")) throw forbidden();
    String key = request.requestKey().toString();
    var previous = db.queryForList("SELECT id FROM booking_additional_work WHERE booking_id=? AND request_key=?", Long.class, bookingId,key);
    if (!previous.isEmpty()) return Map.of("id", previous.getFirst());
    requireInProgress(booking);
    if (db.queryForObject("SELECT COUNT(*) FROM booking_additional_work WHERE booking_id=?", Integer.class, bookingId) >= 30) {
      throw new IllegalArgumentException("Additional work limit reached.");
    }
    var items = new java.util.ArrayList<Item>(request.items() == null ? List.of() : request.items());
    if (Boolean.TRUE.equals(booking.get("materials_included")) &&
        items.stream().anyMatch(item -> "MATERIAL".equals(item.kind()))) {
      throw new IllegalArgumentException("The booked pricing policy includes materials.");
    }
    String type = (String)booking.get("pricing_type");
    boolean hourly = "HOURLY".equals(type), unitBased = "UNIT_BASED".equals(type);
    if ((hourly || unitBased) && items.stream().anyMatch(i -> "LABOUR".equals(i.kind()))) {
      throw new IllegalArgumentException("Metered labour must use additional minutes or quantity at the agreed rate.");
    }
    if (request.extraMinutes() != null && !hourly || request.extraQuantity() != null && !unitBased) {
      throw new IllegalArgumentException("The requested adjustment does not match the booking basis.");
    }
    Integer minutes = null;
    BigDecimal quantity = request.extraQuantity();
    BigDecimal rate = (BigDecimal)booking.get("unit_rate");
    String unit = (String)booking.get("unit_label");
    if (request.extraMinutes() != null) {
      if (!(booking.get("billing_increment_minutes") instanceof Number increment)) {
        throw new IllegalArgumentException("This booking predates agreed duration adjustment increments.");
      }
      minutes = billableMinutes(request.extraMinutes(),increment.intValue());
      BigDecimal charge=rate.multiply(BigDecimal.valueOf(minutes)).divide(BigDecimal.valueOf(60),2,RoundingMode.HALF_UP);
      items.add(new Item("LABOUR","Additional billable time",BigDecimal.ONE,charge));
    } else if (quantity != null) {
      items.add(new Item("LABOUR","Additional billable units",quantity,rate));
    }
    if (request.additionalTravel()!=null) {
      checkTravelLimit(bookingId,booking,request.additionalTravel());
      items.add(new Item("TRAVEL","Additional travel",BigDecimal.ONE,request.additionalTravel()));
    }
    boolean reducing=request.reduction()!=null;
    if (!reducing && request.reductionComponent()!=null) throw new IllegalArgumentException("Specify a reduction amount.");
    if (reducing) checkReductionComponent(bookingId,booking,request.reductionComponent(),request.reduction());
    if (reducing && !items.isEmpty()) throw new IllegalArgumentException("Submit the reduction separately from new work.");
    BigDecimal enteredAmount=reducing?request.reduction().negate():amount(items);
    if (enteredAmount.signum()==0) throw new IllegalArgumentException("An adjustment must change the payable amount.");
    String taxMode=reducing?null:(String)booking.get("tax_mode");
    BigDecimal ratePercent=reducing?null:(BigDecimal)booking.get("tax_percent");
    var charges=BookingTax.split(enteredAmount,BigDecimal.ZERO,BigDecimal.ZERO,taxMode,ratePercent);
    BigDecimal amount=reducing?enteredAmount:charges.labour();
    BigDecimal taxDelta=reducing ? reductionTax(bookingId,booking,amount.negate()) : charges.tax();
    authorizedTotal((BigDecimal)booking.get("total_amount"),amount.add(taxDelta));
    long workId = sql.insert("""
      INSERT INTO booking_additional_work(booking_id,requested_by,request_key,description,reason,amount,
        additional_billable_minutes,additional_billable_units,agreed_metered_rate,agreed_metered_unit,proposed_tax_delta,reduction_component)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?)
      """, bookingId,actorId,key,request.description().trim(),request.reason().trim(),amount,minutes,quantity,minutes == null && quantity == null ? null : rate,quantity == null ? null : unit,taxDelta,request.reductionComponent());
    int line = 0;
    BigDecimal running=BigDecimal.ZERO;
    BigDecimal previousNet=BigDecimal.ZERO;
    for (Item item : items) {
      running=running.add(item.amount());
      BigDecimal nextNet=BookingTax.split(running,BigDecimal.ZERO,BigDecimal.ZERO,taxMode,ratePercent).labour();
      db.update("""
        INSERT INTO booking_additional_work_items(work_id,line_no,kind,description,quantity,unit_price,amount,net_amount)
        VALUES(?,?,?,?,?,?,?,?)
        """, workId,++line,item.kind(),item.description().trim(),item.quantity(),item.unitPrice(),item.amount(),nextNet.subtract(previousNet));
      previousNet=nextNet;
    }
    if (reducing) {
      db.update("""
        INSERT INTO booking_additional_work_items(work_id,line_no,kind,description,quantity,unit_price,amount)
        VALUES(?,1,'DISCOUNT',?,1,?,?)
        """,workId,request.description().trim().substring(0,Math.min(150,request.description().trim().length())),amount,amount);
    }
    media.attach(actorId,FeatureMedia.Purpose.ADDITIONAL_WORK,workId,request.drafts()==null?List.of():request.drafts(),bookingId);
    notify.bookingEvent(bookingId,"ADDITIONAL_WORK_REQUESTED","Review the additional work before approving its price.",
      "Your request is awaiting customer approval.","Additional work requested.","Additional work");
    return Map.of("id", workId);
  }

  @PutMapping("/{workId}/decision")
  @Transactional
  public Map<String, Object> decide(@PathVariable long bookingId, @PathVariable long workId,
      @Valid @RequestBody Decision decision, Authentication actor) {
    var booking = booking(bookingId, true);
    long actorId = user.id(actor);
    if (!"CUSTOMER".equals(user.actor(actor)) || actorId != id(booking, "customer_id")) throw forbidden();
    var requests = db.queryForList("SELECT status,amount,proposed_tax_delta,reduction_component FROM booking_additional_work WHERE id=? AND booking_id=?",workId,bookingId);
    if (requests.isEmpty()) throw forbidden();
    var request = requests.getFirst();
    String status = decision.approved() ? "APPROVED" : "REJECTED";
    if (status.equals(request.get("status"))) return Map.of("status",status);
    requireInProgress(booking);
    if (!"PENDING".equals(request.get("status"))) throw new IllegalArgumentException("This request has already been decided.");
    BigDecimal approvedTaxDelta=null;
    if (decision.approved()) {
      BigDecimal adjustment=(BigDecimal)request.get("amount");
      BigDecimal proposed=(BigDecimal) request.get("proposed_tax_delta");
      if (adjustment.signum()<0) {
        checkReductionComponent(bookingId,booking,(String)request.get("reduction_component"),adjustment.negate());
      } else {
        BigDecimal travel=db.queryForObject("SELECT COALESCE(SUM(amount),0) FROM booking_additional_work_items WHERE work_id=? AND kind='TRAVEL'",BigDecimal.class,workId);
        if (travel.signum()>0) checkTravelLimit(bookingId,booking,travel);
      }
      approvedTaxDelta=adjustment.signum()<0 ? reductionTax(bookingId,booking,adjustment.negate())
          : proposed==null ? BigDecimal.ZERO : proposed;
      if (proposed!=null && approvedTaxDelta.compareTo(proposed)!=0) {
        throw new IllegalArgumentException("The eligible balance changed. Ask the Partner for a fresh reduction.");
      }
      BigDecimal authorized=authorizedTotal((BigDecimal)booking.get("total_amount"),adjustment.add(approvedTaxDelta));
      BigDecimal reductions=db.queryForObject("""
        SELECT COALESCE(SUM(-amount),0) FROM booking_additional_work
        WHERE booking_id=? AND status='APPROVED' AND amount<0
        """,BigDecimal.class,bookingId);
      BigDecimal discounts=((BigDecimal)booking.get("discount_amount")).add(reductions).add(adjustment.min(BigDecimal.ZERO).negate());
      if (authorized.add(discounts).compareTo(MAX_TOTAL)>0) throw new IllegalArgumentException("The adjusted invoice exceeds the supported amount.");
      db.update("UPDATE bookings SET total_amount=?,tax_amount=tax_amount+?,version=version+1 WHERE id=?",authorized,approvedTaxDelta,bookingId);
    }
    db.update("UPDATE booking_additional_work SET status=?,decided_by=?,decided_at=UTC_TIMESTAMP(),approved_tax_delta=? WHERE id=?",status,actorId,approvedTaxDelta,workId);
    notify.bookingEvent(bookingId,"ADDITIONAL_WORK_"+status,"Your additional work decision was saved.",
      decision.approved() ? "The customer approved the additional work." : "The customer declined the additional work.",
      "Additional work decision recorded.","Additional work");
    return Map.of("status",status);
  }

  private void checkTravelLimit(long bookingId,Map<String,Object> booking,BigDecimal charge) {
    BigDecimal limit=(BigDecimal)booking.get("policy_travel_charge");
    BigDecimal approved=db.queryForObject("""
      SELECT COALESCE(SUM(i.amount),0) FROM booking_additional_work_items i
      JOIN booking_additional_work w ON w.id=i.work_id
      WHERE w.booking_id=? AND w.status='APPROVED' AND i.kind='TRAVEL'
      """,BigDecimal.class,bookingId);
    if (limit==null || approved.add(charge).compareTo(limit)>0) {
      throw new IllegalArgumentException("Additional travel exceeds the booked policy limit.");
    }
  }

  private void checkReductionComponent(long bookingId,Map<String,Object> booking,String component,BigDecimal reduction) {
    if (component==null) return; // Older clients and previously recorded requests use the aggregate balance.
    BigDecimal service=(BigDecimal)booking.get("original_service");
    BigDecimal travel=(BigDecimal)booking.get("original_travel");
    BigDecimal discount=(BigDecimal)booking.get("original_discount");
    BigDecimal used=db.queryForObject("""
      SELECT COALESCE(SUM(-amount),0) FROM booking_additional_work
      WHERE booking_id=? AND status='APPROVED' AND amount<0
        AND (reduction_component=? OR reduction_component IS NULL)
      """,BigDecimal.class,bookingId,component);
    if (used.add(reduction).compareTo(reductionComponentBase(component,service,travel,discount))>0) {
      throw new IllegalArgumentException("Reduction exceeds the eligible original component balance.");
    }
  }

  static BigDecimal reductionComponentBase(String component,BigDecimal service,BigDecimal travel,BigDecimal discount) {
    return ("SERVICE".equals(component) ? service.subtract(discount)
        : travel.subtract(discount.subtract(service).max(BigDecimal.ZERO))).max(BigDecimal.ZERO);
  }

  private BigDecimal reductionTax(long bookingId,Map<String,Object> booking,BigDecimal reduction) {
    BigDecimal rate=(BigDecimal)booking.get("tax_percent");
    BigDecimal used=db.queryForObject("""
      SELECT COALESCE(SUM(-amount),0) FROM booking_additional_work
      WHERE booking_id=? AND status='APPROVED' AND amount<0
      """,BigDecimal.class,bookingId);
    if (rate==null) {
      if (((BigDecimal)booking.get("tax_amount")).signum()!=0) throw new IllegalArgumentException("No immutable tax basis exists for this booking.");
      BigDecimal original=(BigDecimal)booking.get("original_tax_base");
      if (original!=null && used.add(reduction).compareTo(original)>0) {
        throw new IllegalArgumentException("Reduction exceeds the eligible original charge balance.");
      }
      return BigDecimal.ZERO;
    }
    return BookingTax.reductionTax((BigDecimal)booking.get("original_tax_base"),(BigDecimal)booking.get("original_tax"),used,reduction,rate);
  }

  private Map<String, Object> booking(long bookingId, boolean lock) {
    var rows = db.queryForList("""
      SELECT b.customer_id,p.user_id provider_user_id,b.status,b.total_amount,b.final_amount,
             b.payment_status,b.payment_verification,b.tax_amount,b.discount_amount,s.tax_mode,s.tax_percent,s.tax_amount AS original_tax,s.labour_amount+s.travel_amount-s.discount_amount AS original_tax_base,s.original_total,s.pricing_type,s.unit_rate,s.unit_label,s.billing_increment_minutes,lp.materials_included,lp.travel_charge AS policy_travel_charge,
             s.labour_amount AS original_service,s.travel_amount AS original_travel,s.discount_amount AS original_discount
      FROM bookings b JOIN providers p ON p.id=b.provider_id
      LEFT JOIN booking_price_snapshots s ON s.booking_id=b.id
      LEFT JOIN service_location_price_policies lp ON lp.id=s.location_policy_id WHERE b.id=?
      """ + (lock ? " FOR UPDATE" : ""),bookingId);
    if (rows.isEmpty()) throw forbidden();
    return rows.getFirst();
  }

  private static void requireInProgress(Map<String, Object> booking) {
    if (!"IN_PROGRESS".equals(booking.get("status")) || booking.get("original_total") == null) {
      throw new IllegalArgumentException("Additional work requires an in-progress booking with a pricing snapshot.");
    }
  }

  static int billableMinutes(int requested,int increment) {
    if (requested < 1 || increment < 1) throw new IllegalArgumentException("Invalid duration or increment.");
    int billable=((requested+increment-1)/increment)*increment;
    if (billable>10080) throw new IllegalArgumentException("Additional duration exceeds seven days.");
    return billable;
  }

  static BigDecimal amount(List<Item> items) {
    return items.stream().map(Item::amount).reduce(BigDecimal.ZERO,BigDecimal::add);
  }

  static BigDecimal authorizedTotal(BigDecimal current,BigDecimal adjustment) {
    if (adjustment.signum()>=0) return checkedTotal(current,adjustment);
    BigDecimal total=current.add(adjustment);
    if (total.signum()<0) throw new IllegalArgumentException("The reduction exceeds the current payable amount.");
    return total;
  }

  static BigDecimal checkedTotal(BigDecimal current, BigDecimal adjustment) {
    BigDecimal total = current.add(adjustment);
    if (adjustment.signum() <= 0 || total.compareTo(MAX_TOTAL) > 0) {
      throw new IllegalArgumentException("The additional amount is invalid or exceeds the booking limit.");
    }
    return total;
  }

  private static long id(Map<String, Object> row, String key) { return ((Number) row.get(key)).longValue(); }
  private static ForbiddenException forbidden() { return new ForbiddenException("Booking not found or access denied."); }
}
