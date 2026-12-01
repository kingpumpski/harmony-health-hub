import type { UserRole } from '@/types';

export type Permission =
  | 'dashboard' | 'patients' | 'finance' | 'administration' | 'it_support' | 'registration' | 'appointments' | 'triage' | 'encounters' | 'encounters_amend'
  | 'clinical_operations' | 'inpatient' | 'ward' | 'handover' | 'emergency' | 'theatre' | 'transfusion'
  | 'claims' | 'reports' | 'report_submissions' | 'accounts_approvals' | 'tariff_adjustments'
  | 'department_queue' | 'laboratory' | 'laboratory_results' | 'radiology' | 'radiology_results' | 'pharmacy'
  | 'medication_administration' | 'billing' | 'maternity' | 'telemedicine' | 'fertility'
  | 'dental' | 'procedures' | 'anesthesia' | 'ophthalmology' | 'ai_clinical' | 'users'
  | 'system_library' | 'clinical_references' | 'insurance_companies' | 'offline_sync' | 'data_import' | 'inpatients' | 'meal_orders'
  | 'notifications' | 'outside_lab' | 'financial_reports' | 'inventory' | 'stock_alerts'
  | 'patient_portal' | 'hr' | 'payroll' | 'orders' | 'dietary_plans' | 'create_services' | 'create_items' | 'facility_onboarding';

export const permissionByHref: Record<string, Permission> = {
  '/dashboard':'dashboard','/patients':'patients','/finance':'finance','/administration':'administration','/it-support':'it_support','/registration':'registration','/appointments':'appointments',
  '/vitals':'triage','/encounters':'encounters','/clinical-operations':'clinical_operations','/inpatient':'inpatient','/ward-bed-board':'inpatient',
  '/nursing-handover':'handover','/emergency-board':'emergency','/theatre-board':'theatre','/transfusion-board':'transfusion',
  '/insurance-claims':'claims','/reports':'reports','/reports/submissions':'report_submissions','/accounts-approvals':'accounts_approvals',
  '/billing/tariffs':'tariff_adjustments','/department-queue':'department_queue','/laboratory':'laboratory','/lab-results':'laboratory_results',
  '/radiology':'radiology','/clinical-results':'radiology_results','/pharmacy':'pharmacy','/medications':'medication_administration',
  '/billing':'billing','/maternity':'maternity','/telemedicine':'telemedicine','/fertility':'fertility','/dental':'dental',
  '/procedures':'procedures','/anesthesia':'anesthesia','/ophthalmology':'ophthalmology','/ai-clinical':'ai_clinical',
  '/admin/users':'users','/admin/system':'system_library','/admin/clinical-references':'clinical_references','/admin/insurance-companies':'insurance_companies','/admin/offline-sync':'offline_sync','/admin/data-import':'data_import',
  '/inpatients':'inpatients','/menu':'meal_orders','/notifications':'notifications','/outside-lab':'outside_lab',
  '/financial-reports':'financial_reports','/inventory':'inventory','/stock-alerts':'stock_alerts','/patient-portal':'patient_portal','/hr':'hr','/payroll':'payroll',
  '/orders':'orders','/dietary-plans':'dietary_plans','/admin/facility-onboarding':'facility_onboarding',
};

export const rolePermissions: Record<UserRole, Permission[]> = {
  admin: [...Object.values(permissionByHref), 'encounters_amend','create_services','create_items'],
  practitioner: ['dashboard','appointments','patients','encounters','clinical_operations','inpatient','emergency','theatre','transfusion','department_queue','radiology_results','laboratory_results','reports','dental','procedures','anesthesia','medication_administration','telemedicine','fertility','ophthalmology','ai_clinical'],
  nurse: ['dashboard','patients','appointments','triage','encounters','clinical_operations','inpatient','ward','handover','emergency','theatre','transfusion','inpatients','medication_administration','meal_orders','laboratory_results','radiology_results'],
  specialist_nurse: ['dashboard','patients','appointments','triage','encounters','clinical_operations','inpatient','ward','handover','emergency','theatre','transfusion','inpatients','medication_administration','ai_clinical','laboratory_results','radiology_results'],
  midwife: ['dashboard','maternity','fertility','inpatient','handover','clinical_operations','emergency','theatre','transfusion','triage','medication_administration','laboratory_results','radiology_results'],
  radiologist: ['dashboard','radiology','department_queue','patients','notifications','ai_clinical','create_services'],
  radiology_technician: ['dashboard','radiology','department_queue','patients','notifications','create_services'],
  front_desk: ['dashboard','patients','registration','appointments','triage','finance','billing'],
  accountant: ['dashboard','finance','hr','payroll','clinical_operations','reports','billing','tariff_adjustments','claims','accounts_approvals','financial_reports','create_services'],
  lab_technician: ['dashboard','department_queue','laboratory','outside_lab','reports','create_items','create_services'],
  pharmacist: ['dashboard','department_queue','pharmacy','medication_administration','inventory','stock_alerts','create_items','create_services'],
  canteen: ['dashboard','meal_orders','orders','dietary_plans'],
  patient: ['dashboard','patient_portal','appointments','telemedicine','billing','meal_orders'],
  physiotherapist: ['dashboard','patients','appointments','encounters','clinical_operations','department_queue','procedures','laboratory_results','radiology_results','notifications','billing'],
  ophthalmologist: ['dashboard','patients','appointments','encounters','clinical_operations','department_queue','ophthalmology','laboratory_results','radiology_results','medication_administration','notifications','billing'],
  dentist: ['dashboard','patients','appointments','encounters','clinical_operations','department_queue','dental','procedures','laboratory_results','radiology_results','medication_administration','notifications','billing'],
  dietician: ['dashboard','patients','appointments','encounters','clinical_operations','department_queue','dietary_plans','meal_orders','laboratory_results','radiology_results','notifications','billing'],
  system_superuser: [...Object.values(permissionByHref), 'encounters_amend','create_services','create_items'],
  it_admin: ['dashboard','it_support','hr','payroll','notifications','offline_sync','encounters_amend','ward','insurance_companies'],
};

export function getDefaultPermissions(role: UserRole): Permission[] {
  return rolePermissions[role] ?? rolePermissions.patient;
}