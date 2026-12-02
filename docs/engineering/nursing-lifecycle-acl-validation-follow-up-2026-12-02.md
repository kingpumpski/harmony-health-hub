# Nursing lifecycle ACL validation follow-up — 2026-12-02

## Scope

This is a test-coverage improvement for the existing forward-only nursing lifecycle privilege repair. It does not add or alter a database migration.

The ordered source chain remains:

1. `20261127100200_restore_nursing_handover_ward_link.sql` restores the nullable, validated `ward_id` foreign key and index expected by the facility-aware handover RPC.
2. `20261127103000_lock_nursing_lifecycle_table_writes.sql` revokes all table privileges from PUBLIC, anon and authenticated on `nursing_shift_handovers` and `nursing_care_plans`, then restores authenticated SELECT only. Existing RLS continues to govern row visibility.

## Gap corrected

The 15-assertion pgTAP contract already checked RLS, authenticated read access, denial of direct INSERT/UPDATE/DELETE, anonymous access denial, approved SECURITY DEFINER RPC availability and the ward-link schema prerequisite. It did not explicitly assert denial of the other PostgreSQL 17 table privileges.

Expanded the database contract to 17 assertions. The two added assertions verify that authenticated and anonymous roles have no TRUNCATE, REFERENCES, TRIGGER or MAINTAIN privileges on either nursing lifecycle table. The anonymous-role check also detects privileges inherited through PUBLIC.

Updated the source-level collision contract to require the 17-assertion plan and the four elevated privilege checks.

## Validation boundary

- Source files and tests are committed on the migration-governance branch.
- The database contract has not yet run against PostgreSQL because the historical migration identity gate still blocks clean replay before Supabase startup.
- No migration was applied, no hosted database was changed, and no historical migration was edited.
- This is not evidence of effective hosted ACL state; runtime proof still requires a verified disposable clean-bootstrap and upgrade replay.
