import fs from 'node:fs';

const read = (path) => fs.readFileSync(path, 'utf8');
const migrationPath = 'supabase/migrations/20261001152635_clinician_report_only_access.sql';
const migration = read(migrationPath);
const panelMigration = read('supabase/migrations/20261013180000_laboratory_test_panels.sql');
const specialistReviewMigration = read('supabase/migrations/20261201090000_enable_specialist_clinical_result_review.sql');
const pharmacyPermissionMigration = read('supabase/migrations/20261001152820_remove_practitioner_pharmacy_permission.sql');
const app = read('src/App.tsx');
const sidebar = read('src/components/layout/Sidebar.tsx');
const permissions = read('src/lib/permissions.ts');
const labResultsPage = read('src/pages/LaboratoryResults.tsx');
const radiologyResultsPage = read('src/pages/ClinicalResults.tsx');
const workflowSummary = read('src/components/WorkflowSummary.tsx');
const dashboardLayout = read('src/components/layouts/DashboardLayout.tsx');
const roleDashboard = read('src/pages/dashboard/RoleOperationalDashboard.tsx');
const practitionerDashboard = read('src/pages/dashboard/PractitionerDashboard.tsx');
const laboratoryDashboard = read('src/pages/Laboratory.tsx');

function assert(name, condition) {
  if (!condition) throw new Error(`Clinical report access contract failed: ${name}`);
}

function sidebarRoleBlock(role) {
  const start = sidebar.indexOf(`  ${role}: [`);
  const remainder = sidebar.slice(start + 3);
  const nextRoleOffset = remainder.search(/\n  [a-z_]+: \[/);
  return sidebar.slice(start, nextRoleOffset === -1 ? sidebar.length : start + 3 + nextRoleOffset);
}

const labWorkspace = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.get_laboratory_workspace'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.get_laboratory_workspace')
);
const imagingWorkspace = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.get_imaging_workspace'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.get_imaging_workspace')
);
const labReportRpc = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_lab_results'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.get_clinician_lab_results')
);
const imagingReportRpc = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_imaging_results'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.get_clinician_imaging_results')
);
const currentLabReportRpc = panelMigration.slice(
  panelMigration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_lab_results'),
  panelMigration.indexOf('REVOKE ALL ON FUNCTION public.get_clinician_lab_results')
);
const specialistLabReportRpc = specialistReviewMigration.slice(
  specialistReviewMigration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_lab_results'),
  specialistReviewMigration.indexOf('CREATE OR REPLACE FUNCTION public.acknowledge_imaging_result')
);
const specialistImagingReportRpc = specialistReviewMigration.slice(
  specialistReviewMigration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_imaging_results'),
  specialistReviewMigration.indexOf('CREATE OR REPLACE FUNCTION public.get_clinician_lab_results')
);

assert('laboratory worklist excludes cancelled and payment-pending orders',
  labWorkspace.includes("o.status <> 'cancelled'") && labWorkspace.includes("so.status = 'pending_payment_approval'") && labWorkspace.includes("so.order_type = 'lab'"));
assert('imaging worklist excludes payment-pending orders',
  imagingWorkspace.includes("io.status IN ('released', 'in_progress', 'completed')"));
assert('laboratory operational workspace is restricted to administrators and lab technicians',
  labWorkspace.includes("public.has_role(auth.uid(), 'admin')") &&
  labWorkspace.includes("public.has_role(auth.uid(), 'lab_technician')") &&
  !/public\.has_role\(auth\.uid\(\), '(?:practitioner|nurse|midwife|specialist_nurse|radiologist)'\)/.test(labWorkspace));
assert('imaging operational workspace is restricted to imaging staff and administrators',
  imagingWorkspace.includes("public.has_role(auth.uid(), 'admin')") &&
  imagingWorkspace.includes("public.has_role(auth.uid(), 'radiologist')") &&
  imagingWorkspace.includes("public.has_role(auth.uid(), 'radiology_technician')") &&
  !imagingWorkspace.includes("public.has_role(auth.uid(), 'practitioner')"));
assert('clinician lab report RPC returns approved results only',
  labReportRpc.includes("r.status = 'approved'") &&
  labReportRpc.includes("o.status = 'approved'") &&
  labReportRpc.includes('public.current_user_has_facility_access') &&
  labReportRpc.includes('o.ordered_by = uid OR e.practitioner_id = uid'));
assert('latest clinician lab report RPC remains approved-only and restricted to clinical reviewer roles',
  currentLabReportRpc.includes("public.has_role(uid,'practitioner')") &&
  currentLabReportRpc.includes("public.has_role(uid,'specialist_nurse')") &&
  currentLabReportRpc.includes("r.status='approved'") &&
  currentLabReportRpc.includes("o.status='approved'") &&
  currentLabReportRpc.includes('public.current_user_has_facility_access') &&
  !currentLabReportRpc.includes("public.has_role(uid,'lab_technician')"));
assert('specialist result review is facility-scoped and returns completed/approved reports only',
  ['physiotherapist', 'ophthalmologist', 'dentist', 'dietician'].every((role) =>
    specialistLabReportRpc.includes(`public.has_role(uid,'${role}')`) &&
    specialistImagingReportRpc.includes(`public.has_role(uid,'${role}')`)) &&
  specialistLabReportRpc.includes("r.status='approved' AND o.status='approved'") &&
  specialistImagingReportRpc.includes("WHERE io.status='completed'") &&
  specialistLabReportRpc.includes('public.current_user_has_facility_access') &&
  specialistImagingReportRpc.includes('public.current_user_has_facility_access') &&
  !specialistLabReportRpc.includes("public.has_role(uid,'lab_technician')") &&
  !specialistImagingReportRpc.includes("public.has_role(uid,'radiologist')"));
assert('specialist acknowledgement remains restricted to approved/completed facility-scoped reports',
  specialistReviewMigration.includes("r.status='approved' AND o.status='approved'") &&
  specialistReviewMigration.includes("WHERE io.id=_result_id AND io.status='completed'") &&
  specialistReviewMigration.includes('REVOKE ALL ON FUNCTION public.acknowledge_lab_result(uuid) FROM PUBLIC,anon') &&
  specialistReviewMigration.includes('REVOKE ALL ON FUNCTION public.acknowledge_imaging_result(uuid) FROM PUBLIC,anon'));
assert('specialist navigation permissions are seeded in the database role-permission catalog',
  specialistReviewMigration.includes('INSERT INTO public.role_permissions(role,permission_key)') &&
  specialistReviewMigration.includes("('physiotherapist','laboratory_results'),('physiotherapist','radiology_results')") &&
  specialistReviewMigration.includes('ON CONFLICT(role,permission_key) DO NOTHING'));
assert('clinician imaging report RPC returns completed reports only',
  imagingReportRpc.includes("io.status = 'completed'") &&
  imagingReportRpc.includes('public.current_user_has_facility_access') &&
  imagingReportRpc.includes('io.requested_by = uid OR e.practitioner_id = uid'));
const startImaging = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.start_imaging_order'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.start_imaging_order')
);
const completeImaging = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.complete_imaging_order'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.complete_imaging_order')
);
const approveLab = migration.slice(
  migration.indexOf('CREATE OR REPLACE FUNCTION public.approve_lab_result'),
  migration.indexOf('REVOKE ALL ON FUNCTION public.approve_lab_result')
);
assert('imaging acquisition start is restricted to imaging staff',
  startImaging.includes("public.has_role(uid, 'radiology_technician')") &&
  startImaging.includes("public.has_role(uid, 'radiologist')") &&
  !startImaging.includes("public.has_role(uid, 'practitioner')") &&
  !startImaging.includes("public.has_role(uid, 'nurse')"));
assert('radiology report completion is restricted to radiologists and administrators',
  completeImaging.includes("public.has_role(uid, 'radiologist')") &&
  completeImaging.includes("public.has_role(uid, 'admin')") &&
  !completeImaging.includes("public.has_role(uid, 'practitioner')") &&
  !completeImaging.includes("public.has_role(uid, 'radiology_technician')") &&
  completeImaging.includes("'/clinical-results'"));
assert('laboratory result approval is restricted to lab technicians and administrators',
  approveLab.includes("public.has_role(uid, 'lab_technician')") &&
  approveLab.includes("public.has_role(uid, 'admin')") &&
  !approveLab.includes("public.has_role(uid, 'practitioner')") &&
  approveLab.includes('r.patient_id IS DISTINCT FROM o.patient_id') &&
  approveLab.includes("'/lab-results'"));

assert('report RPCs are not executable by anonymous callers',
  migration.includes('REVOKE ALL ON FUNCTION public.get_clinician_lab_results(integer) FROM PUBLIC, anon') &&
  migration.includes('REVOKE ALL ON FUNCTION public.get_clinician_imaging_results(integer) FROM PUBLIC, anon'));
assert('laboratory results route renders the report-only page',
  app.includes('<Route path="/lab-results" element={<RoleGuard allowedRoles={resultReviewRoles}><LaboratoryResults /></RoleGuard>} />') &&
  app.includes("const LaboratoryResults = lazyWithChunkRecovery(() => import('./pages/LaboratoryResults'))"));
assert('diagnostic department routes remain role-restricted',
  app.includes('<Route path="/laboratory" element={<RoleGuard allowedRoles={laboratoryWorkspaceRoles}><Laboratory /></RoleGuard>} />') &&
  app.includes('<Route path="/radiology" element={<RoleGuard allowedRoles={radiologyWorkspaceRoles}><Imaging /></RoleGuard>} />'));
assert('clinician navigation exposes report links but not diagnostic workspaces',
  sidebar.slice(sidebar.indexOf('  practitioner:'), sidebar.indexOf('  nurse:')).includes("'/lab-results'") &&
  sidebar.slice(sidebar.indexOf('  practitioner:'), sidebar.indexOf('  nurse:')).includes("'/clinical-results'") &&
  !sidebar.slice(sidebar.indexOf('  practitioner:'), sidebar.indexOf('  nurse:')).includes("'/laboratory'") &&
  !sidebar.slice(sidebar.indexOf('  practitioner:'), sidebar.indexOf('  nurse:')).includes("'/radiology'"));
assert('clinical defaults do not grant practitioner diagnostic workspace permissions',
  !permissions.slice(permissions.indexOf('  practitioner:'), permissions.indexOf('  nurse:')).includes("'laboratory'") &&
  !permissions.slice(permissions.indexOf('  practitioner:'), permissions.indexOf('  nurse:')).includes("'radiology'") &&
  !permissions.slice(permissions.indexOf('  practitioner:'), permissions.indexOf('  nurse:')).includes("'pharmacy'"));
assert('practitioner database permissions exclude pharmacy workspace access',
  pharmacyPermissionMigration.includes("DELETE FROM public.role_permissions") &&
  pharmacyPermissionMigration.includes("role = 'practitioner'") &&
  pharmacyPermissionMigration.includes("permission_key = 'pharmacy'"));

assert('clinician laboratory report page is read-only',
  labResultsPage.includes("rpc('get_clinician_lab_results'") &&
  !labResultsPage.includes("rpc('approve_lab_result'") &&
  !labResultsPage.includes("rpc('enter_lab_result") &&
  !labResultsPage.includes("rpc('collect_lab_sample'"));
assert('radiology report page uses the scoped report RPC',
  radiologyResultsPage.includes("rpc('get_clinician_imaging_results'") &&
  !radiologyResultsPage.includes(".from('imaging_orders')"));
assert('practitioner dashboard shortcuts do not link to diagnostic workspaces',
  workflowSummary.slice(workflowSummary.indexOf("if (role === 'practitioner')"), workflowSummary.indexOf("if (role === 'nurse'"))
    .includes("make('Laboratory results','/lab-results'") &&
  workflowSummary.slice(workflowSummary.indexOf("if (role === 'practitioner')"), workflowSummary.indexOf("if (role === 'nurse'"))
    .includes("make('Radiology results','/clinical-results'") &&
  !workflowSummary.slice(workflowSummary.indexOf("if (role === 'practitioner')"), workflowSummary.indexOf("if (role === 'nurse'"))
    .includes("'/laboratory'") &&
  !workflowSummary.slice(workflowSummary.indexOf("if (role === 'practitioner')"), workflowSummary.indexOf("if (role === 'nurse'"))
    .includes("'/radiology'"));
assert('result review remains distinct from diagnostic operator permissions',
  app.includes("const laboratoryWorkspaceRoles = ['admin', 'it_admin', 'lab_technician']") &&
  app.includes("const radiologyWorkspaceRoles = ['admin', 'radiologist', 'radiology_technician']") &&
  app.includes("'physiotherapist', 'ophthalmologist', 'dentist', 'dietician'] as const") &&
  !permissions.slice(permissions.indexOf('  ophthalmologist:'), permissions.indexOf('  dentist:')).includes("'radiology'") &&
  !permissions.slice(permissions.indexOf('  dentist:'), permissions.indexOf('  dietician:')).includes("'radiology'") &&
  !permissions.slice(permissions.indexOf('  ophthalmologist:'), permissions.indexOf('  dentist:')).includes("'laboratory'") &&
  !permissions.slice(permissions.indexOf('  dentist:'), permissions.indexOf('  dietician:')).includes("'laboratory'"));
assert('dashboard metrics deduplicate labels across primary and secondary sections',
  dashboardLayout.includes('const uniqueKpis') && dashboardLayout.includes('seenLabels.has(key)'));
assert('empty dashboards do not render a generic system-alert panel or duplicate quick-action links',
  !roleDashboard.includes('title="System Alerts"') &&
  roleDashboard.includes('candidate.href === action.href && candidate.label === action.label'));
assert('practitioner dashboard shortcuts lead to distinct operational destinations',
  practitionerDashboard.includes("href: '/appointments'") &&
  practitionerDashboard.includes("href: '/lab-results'") &&
  practitionerDashboard.includes("href: '/clinical-results'") &&
  !practitionerDashboard.includes("href: '/encounters'"));
assert('specialist result review routes and navigation include all clinical specialist roles',
  ['physiotherapist', 'ophthalmologist', 'dentist', 'dietician'].every((role) =>
    app.includes(`'${role}'`) &&
    sidebarRoleBlock(role).includes("'/lab-results'") &&
    sidebarRoleBlock(role).includes("'/clinical-results'")));
assert('laboratory panels are accessed within the laboratory module, not through a duplicate sidebar entry',
  laboratoryDashboard.includes('Manage laboratory panels') &&
  !sidebar.includes("item(FlaskConical, 'Laboratory Panels'"));

console.log('Clinical report-only access contract passed');
