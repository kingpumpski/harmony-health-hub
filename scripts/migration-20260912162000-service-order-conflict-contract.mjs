import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const root = process.cwd();
const migration = (name) => readFile(path.join(root, 'supabase', 'migrations', name), 'utf8');
const [canonical, lifecycle, divergent, compatibility, dashboard, hardening] = await Promise.all([
  migration('20260911004959_e283cf8c-f6e8-4347-b4c0-689d591d33e4.sql'),
  migration('20260911233000_phase2_service_order_payment_gating.sql'),
  migration('20260912162000_hims_workflow_completion.sql'),
  migration('20260912162001_hims_workflow_completion.sql'),
  migration('20260929200000_role_dashboard_kpi_cleanup.sql'),
  migration('20260916100000_harden_service_order_override_and_release_contract.sql'),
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

console.log('[migration-20260912162000-service-order-conflict] PASS: canonical status model, divergent state fields, compatibility follow-up, downstream dependencies, public search_path, and full-row patient audit risks are pinned; historical migrations remain blocked pending forward reconciliation.');
