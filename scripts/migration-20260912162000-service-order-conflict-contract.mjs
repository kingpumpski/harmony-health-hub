import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const root = process.cwd();
const writeBoundaryRepair = await readFile(path.join(root, 'supabase', 'migrations', '20261202110000_restore_service_order_rpc_only_write_boundary.sql'), 'utf8');
const [labWorkspace, labCatalogueCreate, labPage, labPanelManager] = await Promise.all([
  readFile(path.join(root, 'supabase', 'migrations', '20261012160000_scope_laboratory_workspace_to_active_facility.sql'), 'utf8'),
  readFile(path.join(root, 'supabase', 'migrations', '20261012161000_create_laboratory_catalogue_parameters.sql'), 'utf8'),
  readFile(path.join(root, 'src', 'pages', 'Laboratory.tsx'), 'utf8'),
  readFile(path.join(root, 'src', 'components', 'laboratory', 'LabTestGroupsManager.tsx'), 'utf8'),
]);
const migration = (name) => readFile(path.join(root, 'supabase', 'migrations', name), 'utf8');
const [canonical, lifecycle, divergent, compatibility, dashboard, hardening, auditCollision, finalization] = await Promise.all([
  migration('20260911004959_e283cf8c-f6e8-4347-b4c0-689d591d33e4.sql'),
  migration('20260911233000_phase2_service_order_payment_gating.sql'),
  migration('20260912162000_hims_workflow_completion.sql'),
  migration('20260912162001_hims_workflow_completion.sql'),
  migration('20260929200000_role_dashboard_kpi_cleanup.sql'),
  migration('20260916100000_harden_service_order_override_and_release_contract.sql'),
  migration('20260912162000_clinical_change_audit_hardening.sql'),
  migration('20260912250000_reconciliation_finalization.sql'),
]);

assert.match(canonical, /CREATE TABLE public\.service_orders\s*\([\s\S]*?\bstatus\s+TEXT\s+NOT NULL/i,
  'The original service-order table must establish status as the canonical state field');
assert.match(lifecycle, /ALTER TABLE public\.service_orders\s+ADD COLUMN IF NOT EXISTS invoice_item_id/i,
  'The payment lifecycle migration must extend, not recreate, the canonical service-order table');
assert.match(lifecycle, /ADD CONSTRAINT service_orders_status_check\s+CHECK\s*\(status IN \('pending_payment_approval','released','in_progress','completed','cancelled'\)\)/i,
  'The canonical lifecycle state vocabulary must remain explicit');
const divergentServiceOrders = divergent.match(/CREATE TABLE IF NOT EXISTS public\.service_orders\s*\(([\s\S]*?)\n\);/i)?.[1];
assert.ok(divergentServiceOrders, 'The divergent service_orders declaration must remain present');
assert.match(divergentServiceOrders, /payment_status\s+TEXT/i, 'The divergent definition must expose payment_status');
assert.match(divergentServiceOrders, /fulfillment_status\s+TEXT/i, 'The divergent definition must expose fulfillment_status');
assert.doesNotMatch(divergentServiceOrders, /\bstatus\s+TEXT/i,
  'The divergent HIMS definition must not be mistaken for the canonical status-based model');
assert.match(divergent, /ON public\.service_orders\s*\(department,\s*fulfillment_status,\s*priority,\s*created_at\)/i,
  'The divergent migration index dependency must remain documented and detectable');
assert.match(divergent, /NEW\.fulfillment_status/i,
  'The divergent trigger dependency must remain documented and detectable');
assert.match(compatibility, /ALTER TABLE public\.service_orders[\s\S]*?ADD COLUMN IF NOT EXISTS payment_status TEXT[\s\S]*?ADD COLUMN IF NOT EXISTS fulfillment_status TEXT/i,
  'The subsequent compatibility migration must remain recognized as extending the divergent dual-state model, not converting it to canonical status');
assert.match(hardening, /service_orders\.status|v_order\.status|NEW\.status|OLD\.status/i,
  'The later release/override hardening must continue to use the canonical status field');
assert.match(dashboard, /FROM public\.service_orders WHERE status IN/i,
  'The dashboard must continue to consume the canonical status field');
assert.match(divergent, /SET search_path\s*=\s*public/i,
  'The divergent migration search_path exposure must remain visible for security review');
assert.match(divergent, /to_jsonb\(OLD\)[\s\S]*to_jsonb\(NEW\)/i,
  'Full-row patient audit capture must remain visible for privacy/data-minimization review');

// The shipped application must use the single canonical service_orders.status
// lifecycle. The abandoned dual-state helper had no callers and is removed.
const [workflowClient, accountsPage, departmentQueue, himsHelpers] = await Promise.all([
  readFile(path.join(root, 'src/lib/workflow.ts'), 'utf8'),
  readFile(path.join(root, 'src/pages/AccountsApprovals.tsx'), 'utf8'),
  readFile(path.join(root, 'src/pages/DepartmentQueue.tsx'), 'utf8'),
  readFile(path.join(root, 'src/lib/himsWorkflow.ts'), 'utf8'),
]);
assert.match(workflowClient, /status:\s*ServiceOrderStatus/i, 'The workflow client must type service-order state through canonical status');
assert.match(workflowClient, /rpc\('release_service_order'/i, 'Accounts release must use the authoritative release RPC');
assert.match(workflowClient, /rpc\('mark_service_order_in_progress'/i, 'Department start must use the authoritative lifecycle RPC');
assert.match(workflowClient, /rpc\('complete_service_order'/i, 'Department completion must use the authoritative lifecycle RPC');
assert.match(accountsPage, /select\('id,patient_id,service_name,department,amount,status,invoice_id/i, 'Accounts worklist must read the canonical status column');
assert.match(accountsPage, /\.eq\('status',\s*filter\)/i, 'Accounts filtering must use canonical status');
assert.match(departmentQueue, /service_order_status:\s*ServiceOrderStatus/i, 'Department queue projection must expose canonical service-order status');
assert.doesNotMatch(himsHelpers, /ServiceOrderPaymentStatus|ServiceOrderFulfillmentStatus|ServiceOrderWorkflowState|canReleaseServiceOrder|applyServiceOrderPayment/,
  'Unused alternate payment_status/fulfillment_status state machine must not remain in application helpers');
assert.doesNotMatch(workflowClient + accountsPage + departmentQueue, /payment_status|fulfillment_status/,
  'Application service-order clients must not depend on the divergent dual-state columns');


const legacyCatalog = canonical.match(/CREATE TABLE public\.lab_test_catalog\s*\(([\s\S]*?)\n\);/i)?.[1];
const legacyParameters = canonical.match(/CREATE TABLE public\.lab_test_parameters\s*\(([\s\S]*?)\n\);/i)?.[1];
assert.ok(legacyCatalog, 'The original laboratory catalogue definition must remain inspectable');
assert.ok(legacyParameters, 'The original laboratory parameter definition must remain inspectable');
const legacyFacilitySettings = canonical.match(/CREATE TABLE public\.facility_settings\s*\(([\s\S]*?)\n\);/i)?.[1];
const himsFacilitySettings = divergent.match(/CREATE TABLE IF NOT EXISTS public\.facility_settings\s*\(([\s\S]*?)\n\);/i)?.[1];
const himsCatalog = divergent.match(/CREATE TABLE IF NOT EXISTS public\.lab_test_catalog\s*\(([\s\S]*?)\n\);/i)?.[1];
const himsParameters = divergent.match(/CREATE TABLE IF NOT EXISTS public\.lab_test_parameters\s*\(([\s\S]*?)\n\);/i)?.[1];
assert.match(legacyFacilitySettings ?? '', /id TEXT PRIMARY KEY/i);
assert.match(himsFacilitySettings ?? '', /id UUID PRIMARY KEY/i);
assert.match(workflowClient, /from\('facility_settings'\)\.select\('payment_flow'\)\.eq\('id',\s*'default'\)/i,
  'The current payment-flow reader still expects the legacy text singleton key and must be reconciled with the UUID HIMS declaration before schema consolidation');
assert.ok(compatibility.includes('ADD COLUMN IF NOT EXISTS country_code CHAR(2)'), 'The follow-up should be recognized as adding selected facility settings columns');
assert.doesNotMatch(compatibility, /ALTER TABLE public\.facility_settings[\s\S]*ALTER COLUMN id|ALTER COLUMN id TYPE/i,
  'The follow-up does not reconcile the legacy facility_settings identity type');
assert.match(himsCatalog ?? '', /specimen_type TEXT/i);
assert.match(himsCatalog ?? '', /interpretation_notes TEXT/i);
assert.match(himsParameters ?? '', /code TEXT NOT NULL/i);
assert.match(himsParameters ?? '', /value_type TEXT NOT NULL/i);
assert.match(legacyCatalog, /specimen TEXT/i);
assert.match(legacyCatalog, /method TEXT/i);
assert.match(legacyCatalog, /price NUMERIC/i);
assert.doesNotMatch(legacyCatalog, /specimen_type|interpretation_notes/i);
assert.match(legacyParameters, /display_order INTEGER/i);
assert.doesNotMatch(legacyParameters, /\bcode TEXT|value_type|reference_low|reference_high|reference_text|sort_order/i);
assert.doesNotMatch(compatibility, /ALTER TABLE public\.lab_test_catalog\s+(?:ADD\s+(?:COLUMN|CONSTRAINT)|ALTER\s+COLUMN|DROP\s+(?:COLUMN|CONSTRAINT)|RENAME\s+COLUMN)/i,
  'The follow-up must not be treated as a complete reconciliation of the legacy lab catalogue; RLS enablement is not a column/schema reconciliation');
assert.match(compatibility, /ADD COLUMN IF NOT EXISTS sort_order INTEGER/i);
assert.doesNotMatch(compatibility, /ADD COLUMN IF NOT EXISTS code TEXT|ADD COLUMN IF NOT EXISTS value_type|ADD COLUMN IF NOT EXISTS reference_low|ADD COLUMN IF NOT EXISTS reference_high|ADD COLUMN IF NOT EXISTS reference_text/i,
  'The follow-up only adds sort_order; it does not reconcile the full legacy parameter contract');

// The current laboratory workspace is deliberately served from the newer
// lab_test_catalogue contract. The older relational lab_test_catalog and
// lab_test_parameters tables remain a separate legacy schema and are not
// silently interchangeable with the JSONB-parameter catalogue.
assert.match(labWorkspace, /SELECT id, test_code, test_name, category, specimen_type, unit,[\s\S]*?active,\s*parameters[\s\S]*?FROM public\.lab_test_catalogue/i,
  'The active-facility laboratory workspace must return the current catalogue and structured JSON parameters');
assert.doesNotMatch(labWorkspace, /FROM public\.lab_test_catalog\b/i,
  'The current workspace must not silently switch to the legacy catalogue');
assert.match(labCatalogueCreate, /INSERT INTO public\.lab_test_catalogue\([\s\S]*?active,parameters/i,
  'Current catalogue creation must persist the structured JSON parameter contract');
assert.match(labPage, /rpc\('get_laboratory_workspace'/i,
  'The Laboratory page must use the facility-scoped workspace RPC');
assert.match(labPage, /lab_test_catalogue_id/i,
  'Laboratory orders must retain their explicit link to the current catalogue');
assert.match(labPanelManager, /rpc\('get_laboratory_test_groups'/i,
  'Panel management must continue to use the current catalogue-linked panel RPC');
assert.doesNotMatch(labPage + labPanelManager, /from\(['"]lab_test_catalog['"]\)|from\(['"]lab_test_parameters['"]\)/i,
  'Current laboratory UI must not query the legacy relational catalogue directly');

assert.match(lifecycle, /DROP POLICY IF EXISTS "staff update service orders"/i);
assert.match(divergent, /CREATE POLICY service_orders_release\s+ON public\.service_orders FOR UPDATE TO authenticated/i,
  'The HIMS migration creates a direct authenticated UPDATE policy after the RPC-only lifecycle migration removed the old policy');
assert.match(divergent, /NEW\.fulfillment_status/i);
assert.doesNotMatch(divergent, /NEW\.status|OLD\.status/i,
  'The dual-state trigger does not validate the canonical status column');
assert.doesNotMatch(finalization, /REVOKE\s+(?:ALL|INSERT\s*,\s*UPDATE|UPDATE)\s+ON public\.service_orders/i,
  'The finalization ACL migration does not revoke authenticated service-order writes');
assert.match(hardening, /v_order\.status/i);
assert.match(auditCollision, /CREATE OR REPLACE FUNCTION public\.audit_clinical_record_change/i);
assert.match(auditCollision, /public\.record_system_audit/i);
assert.match(auditCollision, /'encounters',[\s\S]*?'insurance_claims'/i);
assert.match(divergent, /CREATE TABLE IF NOT EXISTS public\.patient_audit/i);
assert.match(divergent, /CREATE OR REPLACE FUNCTION public\.audit_patient_changes/i);
assert.match(divergent, /CREATE TRIGGER trg_patient_audit/i);

assert.match(writeBoundaryRepair, /DROP POLICY IF EXISTS service_orders_release ON public[.]service_orders/i, 'The forward repair must remove the reintroduced direct UPDATE policy');
assert.match(canonical, /GRANT SELECT, INSERT, UPDATE, DELETE ON public[.]service_orders TO authenticated/i,
  'The original baseline exposes the legacy authenticated table-level UPDATE grant');
assert.match(writeBoundaryRepair, /REVOKE UPDATE ON TABLE public[.]service_orders FROM PUBLIC, anon, authenticated/i,
  'The forward repair must revoke the inherited table-level UPDATE grant, not rely on RLS alone');
console.log('[migration-20260912162000-service-order-conflict] PASS: canonical status model, divergent state fields, compatibility follow-up, downstream dependencies, public search_path, and full-row patient audit risks are pinned; historical migrations remain blocked pending forward reconciliation.');
