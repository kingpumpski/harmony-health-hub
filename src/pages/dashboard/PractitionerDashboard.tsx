import { FilePlus2, FlaskConical, Stethoscope } from 'lucide-react';
import RoleOperationalDashboard from './RoleOperationalDashboard';

export default function PractitionerDashboard() {
  return <RoleOperationalDashboard
    role="practitioner"
    title="Clinician Dashboard"
    subtitle="Your appointments, diagnostic results and inpatient work in one clinical overview."
    actions={[
      { label: 'Start Encounter', href: '/appointments', icon: Stethoscope },
      { label: 'Review Laboratory Results', href: '/lab-results', icon: FlaskConical },
      { label: 'Review Radiology Results', href: '/clinical-results', icon: FilePlus2 },
    ]}
  />;
}
