package com.narayanix.dialoo.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PartnerOffers;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/**
 * Save-and-resume for the Dialoo Partner onboarding wizard, and the catalogue a partner picks services from.
 * Steps 1-2 (account and registration OTP) happen at sign-up; the wizard stores steps 3-10 here until the
 * partner submits the application (POST /providers/apply), which removes the draft.
 */
@RestController @RequestMapping("/api/v1")
public class PartnerOnboardingController {
  static final int MAX_DRAFT_BYTES = 32 * 1024;
  public record Draft(@NotNull @Min(3) @Max(10) Integer step, @NotNull JsonNode data) {}

  private final JdbcTemplate db; private final CurrentUser me; private final ObjectMapper json = new ObjectMapper();
  public PartnerOnboardingController(JdbcTemplate db, CurrentUser me) { this.db = db; this.me = me; }

  /** Where the partner stands: an application already exists, a draft to resume, or nothing yet. */
  @GetMapping("/provider/onboarding")
  public Map<String, Object> progress(Authentication a) throws Exception {
    long uid = me.id(a);
    var out = new LinkedHashMap<String, Object>();
    var provider = db.queryForList("SELECT id,status,public_id FROM providers WHERE user_id=? AND deleted_at IS NULL", uid);
    out.put("provider", provider.isEmpty() ? null : provider.getFirst());
    var draft = db.queryForList("SELECT step,data,updated_at FROM partner_onboarding_progress WHERE user_id=?", uid);
    if (draft.isEmpty() || !provider.isEmpty()) { out.put("step", null); out.put("data", null); out.put("updated_at", null); }
    else {
      out.put("step", draft.getFirst().get("step"));
      Object data = draft.getFirst().get("data");
      out.put("data", json.readTree(data instanceof byte[] b ? new String(b, StandardCharsets.UTF_8) : String.valueOf(data)));
      out.put("updated_at", draft.getFirst().get("updated_at"));
    }
    return out;
  }

  @PutMapping("/provider/onboarding")
  public Map<String, Object> save(@Valid @RequestBody Draft d, Authentication a) throws Exception {
    long uid = me.id(a);
    if (!db.queryForList("SELECT id FROM providers WHERE user_id=?", Long.class, uid).isEmpty()) throw new IllegalArgumentException("Provider application already exists");
    if (!d.data().isObject()) throw new IllegalArgumentException("Onboarding data is invalid.");
    String text = json.writeValueAsString(d.data());
    if (text.getBytes(StandardCharsets.UTF_8).length > MAX_DRAFT_BYTES) throw new IllegalArgumentException("Onboarding data is too large.");
    db.update("""
      INSERT INTO partner_onboarding_progress(user_id,step,data) VALUES(?,?,CAST(? AS JSON))
      ON DUPLICATE KEY UPDATE step=VALUES(step), data=VALUES(data)
      """, uid, d.step(), text);
    return Map.of("step", d.step(), "saved", true);
  }

  @DeleteMapping("/provider/onboarding")
  public Map<String, Object> discard(Authentication a) {
    db.update("DELETE FROM partner_onboarding_progress WHERE user_id=?", me.id(a));
    return Map.of("deleted", true);
  }

  /**
   * Active services of the given categories with what a partner needs to price them: the billing basis, the
   * pricing models that fit it, the Admin's reference price and permitted range, and qualification needs.
   */
  @GetMapping("/provider/catalog")
  public List<Map<String, Object>> catalog(@RequestParam List<Long> categoryIds) {
    if (categoryIds.isEmpty()) return List.of();
    if (categoryIds.size() > PartnerOffers.MAX_CATEGORIES) throw new IllegalArgumentException("Choose at most 10 categories.");
    String in = String.join(",", java.util.Collections.nCopies(categoryIds.size(), "?"));
    var rows = db.queryForList("""
      SELECT s.id,s.name,s.name_hi,s.description,s.description_hi,s.category_id,c.name AS category,c.name_hi AS category_hi,c.icon AS category_icon,
             s.pricing_type,s.unit_label,s.base_price,s.duration_minutes,s.min_partner_price,s.max_partner_price,s.recommended_partner_price,
             s.requires_qualification
      FROM services s JOIN categories c ON c.id=s.category_id
      WHERE s.is_active=TRUE AND c.active=TRUE AND s.category_id IN (%s)
      ORDER BY c.display_order,c.name,s.name
      """.formatted(in), categoryIds.toArray());
    for (var r : rows) r.put("allowed_pricing_models", PartnerOffers.allowedModels((String) r.get("pricing_type")));
    return rows;
  }
}
