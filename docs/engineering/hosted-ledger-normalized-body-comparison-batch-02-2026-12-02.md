# Hosted SQL ledger normalized-body comparison — batch 02

## Scope

This batch continues the deterministic candidate ordering from the 2026-12-02 progress checkpoint. It covers candidate files 61–72 of the 258-file candidate set (zero-based slice 60–72), each compared with ledger rows sharing its version or normalized filename.

Normalization is textual only: SQL comments are removed and whitespace outside quoted tokens is collapsed; quoted strings, identifiers, and dollar-quoted bodies are preserved. A normalized mismatch is not proof of different runtime semantics.

## Batch result

| Measure | Result |
|---|---:|
| Candidate files compared | 12 |
| Candidate-to-ledger comparisons | 12 |
| Normalized SQL body matches | 11 |
| Normalized SQL body mismatches | 1 |

## Comparison register

| Repository candidate | Hosted ledger version | Result |
|---|---|---|
| `20260925180000_facility_notification_onboarding.sql` | `20260925150644` | Match |
| `20260925192000_notification_advisor_reconciliation.sql` | `20260925161337` | Mismatch |
| `20260925193000_notification_performance_reconciliation.sql` | `20260925161522` | Match |
| `20260925194000_notification_facility_policy_finalization.sql` | `20260925161542` | Match |
| `20260925200000_notification_advisor_finalization.sql` | `20260925163034` | Match |
| `20260925210500_notification_provider_priority_control_plane.sql` | `20260925210500` | Match |
| `20260925233000_add_radiology_technician_role.sql` | `20260925230241` | Match |
| `20260925233500_seed_radiology_technician_permissions.sql` | `20260925233744` | Match |
| `20260926001056_fix_has_role_policy_execution_boundary.sql` | `20260926001056` | Match |
| `20260926002111_appointment_clinician_rpc_reconciliation.sql` | `20260926002111` | Match |
| `20260926002122_appointment_clinician_rpc_execute_hardening.sql` | `20260926002122` | Match |
| `20260926003937_harden_report_generation_rls_policies.sql` | `20260926003937` | Match |

## Mismatch follow-up: notification advisor reconciliation

- Repository source: `supabase/migrations/20260925192000_notification_advisor_reconciliation.sql`
- Hosted record: `20260925161337 / notification_advisor_reconciliation`
- Normalized local length: 4,657 characters
- Normalized hosted length: 4,648 characters
- First normalized difference: in the `facility notification config admin manage` policy expression.
- The visible difference is in nested grouping parentheses around the facility-access and role predicates. This is a textual mismatch; no claim of semantic equivalence is made.
- The local filename timestamp differs from the hosted ledger version. The shared name plus similar body is not enough to infer which file was applied or whether this is a later rewrite.
- Disposition: retain both source records, recover provenance, and validate the policy expression against PostgreSQL catalog behavior before assigning a canonical migration identity. No migration was edited or applied.

## Safety and scope

This comparison is read-only. It does not modify hosted migration history, database schema, or migration source files. It does not authorize renaming or deleting either source. The earlier checkpoint's aggregate mismatch register/counts require a consistency audit before cumulative totals are published; this batch is therefore recorded independently rather than silently adjusting the aggregate.
