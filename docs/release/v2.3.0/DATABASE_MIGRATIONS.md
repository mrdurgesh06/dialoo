# Dialoo V2.3.0 — Database migrations

| Range | Release | State in this build |
| --- | --- | --- |
| V1–V32 | V2.2 (already on production) | unchanged in content (checked against git HEAD `8e2230c`) |
| V33–V54 | V2.3 smart pricing, quotations, additional work, location policies, tax, evidence retention, partner tax, revenue drafts, push fencing, Hindi catalogue names | new for production |
| V55 `notification_query_indexes` | V2.3 performance | new for production |
| `R__reporting_views.sql` (repeatable) | updated: reads the V54 `name_hi` columns | re-applied on deploy |

All 55 versioned files were compared (line-ending-insensitive) with the pre-work backup taken on 2026-12-16
(`G:\Narayanix\Backups\dialoo_pre_v230_20261216_170351\migration_sha256.txt`): **0 differences**. No migration was edited,
and no Flyway repair, clean, baseline or checksum override was used. No V56 was needed.

## What V55 does

```sql
CREATE INDEX idx_notif_user_id_audience ON notifications (user_id, id DESC, audience);
CREATE INDEX idx_notif_unread_cover ON notifications (user_id, audience, read_at, id);
```

Additive only. On a 306,109-row table the indexes take 15.5 MB and 17.6 MB.

## Verified (disposable MySQL 8.0.46, never production)

| Check | Result |
| --- | --- |
| Fresh V1 → V55 (56 migrations incl. repeatable), API start-up | 1 min 59 s, success |
| V54 → V55 on the populated benchmark copy | V55 applied in 0.48 s |
| `MigrationUpgradeMySqlTest` (fresh V1→V55, V52→V55, V53→V55; partner-rate upsert; Hindi rename rules) | 3/3 |
| `Revision13MySqlTest`, `FinanceRaceMySqlTest`, `DiscoveryPoliciesMySqlTest` on migrated schemas | 5/5, 7/7, 1/1 |

## Production rules

- Take and restore-test a backup **before** the first V2.3.0 deploy (`ROLLBACK_GUIDE.md`).
- `SPRING_FLYWAY_LOCATIONS=classpath:db/migration` only (no demo data). Do not set `SPRING_FLYWAY_TARGET` below 54.
- Azure Database for MySQL 8.0 is the target engine; the SQL uses MySQL 8.0 features already used by V2.2 (CTEs,
  window functions, `ST_Distance_Sphere`, `INSERT … AS alias ON DUPLICATE KEY UPDATE`). It was not run against Azure itself.
