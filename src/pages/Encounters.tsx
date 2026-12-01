// @ts-nocheck -- generated database types are stale relative to applied migrations; regenerate types to remove.
import RefreshButton from '@/components/ui/RefreshButton';
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useNavigate, useParams, useSearchParams } from "react-router-dom";
import {
  AlertTriangle,
  BedDouble,
  Clock3,
  Pencil,
  Save,
  Send,
  FileText,
  HeartPulse,
  History,
  Pill,
  Plus,
  ShieldAlert,
  Stethoscope,
  X,
  RefreshCw,
  Search,
  FlaskConical,
  ScanLine,
  ClipboardList,
} from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useAuth } from "@/contexts/AuthContext";
import { toast } from "@/hooks/use-toast";
import OperationalWorklistShell from "@/components/workflow/OperationalWorklistShell";
import WorklistDataTable, { type WorklistColumn, type WorklistFilter } from "@/components/workflow/WorklistDataTable";
import { searchPatientDirectory, type StaffPatient } from "@/lib/patientDirectory";
import { databaseFeatureUpdatingMessage, isMissingLaboratoryPanelFunction, isNetworkFetchError, laboratoryNetworkUnavailableMessage } from "@/lib/labResultAttachments";

interface Patient {
  id: string;
  first_name: string;
  last_name: string;
  patient_code: string;
}
interface Encounter {
  id: string;
  patient_id: string;
  symptoms: string | null;
  clerking_notes: string | null;
  principal_diagnosis: string | null;
  encounter_type?: string | null;
  updated_at?: string | null;
  treatment_plan: string | null;
  status: string;
  admission_id: string | null;
  created_at: string;
  practitioner_id?: string | null;
  submitted_at?: string | null;
  version_no?: number | null;
}
interface Clinician { id: string; first_name: string | null; last_name: string | null; department?: string | null; specialization?: string | null; clinician_role?: string; }
interface Diagnosis {
  id: string;
  encounter_id: string;
  diagnosis: string;
  is_principal: boolean;
}
interface Prescription {
  id: string;
  medication: string;
  dosage: string | null;
  frequency: string | null;
  duration: string | null;
  status: string;
  diagnosis_id?: string | null;
}
interface LabOrder { id:string; test_name:string|null; status:string|null; priority:string|null; created_at:string; }
interface ImagingOrder { id:string; modality:string|null; study_name:string|null; status:string|null; priority:string|null; created_at:string; }
interface ServiceOrder { id:string; service_name:string|null; department:string|null; status:string|null; payment_required:boolean|null; created_at:string; }
interface BMIContext {
  bmi: number | null;
  category: string;
  weight_kg: number | null;
  height_m: number | null;
  recorded_at: string | null;
}
interface ClinicalContext {
  patient?: {
    patient_code?: string;
    name?: string;
    blood_group?: string | null;
    genotype?: string | null;
    allergies?: string | null;
    chronic_conditions?: string | null;
  };
  previous_encounters?: Array<{
    id: string;
    created_at: string;
    status: string;
    principal_diagnosis: string | null;
    symptoms: string | null;
    treatment_plan: string | null;
    diagnoses: string[];
  }>;
  recent_vitals?: Array<{
    recorded_at: string;
    systolic: number | null;
    diastolic: number | null;
    pulse_rate: number | null;
    temperature: number | null;
    oxygen_saturation: number | null;
    priority: string | null;
  }>;
}
const db = supabase as any;

function BMIContextCard({ patientId }: { patientId: string }) {
  const [bmi, setBmi] = useState<BMIContext | null>(null);
  useEffect(() => {
    let active = true;
    const load = async () => {
      setBmi(null);
      try {
        const { data, error } = await db.rpc("get_patient_bmi_context", { _patient_id: patientId });
        if (!active) return;
        if (error) {
          toast({ title: "BMI context unavailable", description: error.message, variant: "destructive" });
          return;
        }
        setBmi((data?.[0] ?? null) as BMIContext | null);
      } catch (loadError) {
        if (!active) return;
        setBmi(null);
        toast({
          title: "BMI context unavailable",
          description: loadError instanceof Error ? loadError.message : "Unable to load BMI context right now.",
          variant: "destructive",
        });
      }
    };
    void load();
    return () => {
      active = false;
    };
  }, [patientId]);
  return (
    <section className="rounded-xl border border-primary/30 bg-primary/5 p-4">
      <div className="flex items-center justify-between gap-3">
        <div>
          <h4 className="text-sm font-semibold flex items-center gap-2"><HeartPulse className="w-4 h-4 text-primary" /> BMI clinical context</h4>
          <p className="text-[11px] text-muted-foreground mt-1">Latest server-calculated measurement</p>
        </div>
        <span className="text-2xl font-bold">{bmi?.bmi ?? "—"}</span>
      </div>
      {bmi && (
        <div className="grid grid-cols-2 gap-2 mt-3 text-xs">
          <span>Category: <b>{bmi.category}</b></span>
          <span>Weight: <b>{bmi.weight_kg ?? "—"} kg</b></span>
          <span>Height: <b>{bmi.height_m ?? "—"} m</b></span>
          <span>Recorded: <b>{bmi.recorded_at ? new Date(bmi.recorded_at).toLocaleDateString() : "—"}</b></span>
        </div>
      )}
      <p className="text-[11px] text-muted-foreground mt-3">BMI is one clinical input alongside age, pregnancy status, diagnoses, examination findings, renal/hepatic function, allergies and medication-specific guidance. It does not automatically determine a prescription or dose.</p>
    </section>
  );
}

function ClinicalSafetyContext({ patientId, encounterId }: { patientId: string; encounterId?: string }) {
  const [context, setContext] = useState<ClinicalContext | null>(null);
  const [loading, setLoading] = useState(false);
  useEffect(() => {
    let active = true;
    const load = async () => {
      setLoading(true);
      setContext(null);
      try {
        const { data, error } = await db.rpc("get_encounter_clinical_context", { _patient_id: patientId, _encounter_id: encounterId ?? null });
        if (!active) return;
        if (error) {
          setContext(null);
          toast({ title: "Clinical history unavailable", description: error.message, variant: "destructive" });
          return;
        }
        setContext((data ?? null) as ClinicalContext | null);
      } catch (loadError) {
        if (!active) return;
        setContext(null);
        toast({
          title: "Clinical history unavailable",
          description: loadError instanceof Error ? loadError.message : "Unable to load patient safety context right now.",
          variant: "destructive",
        });
      } finally {
        if (active) setLoading(false);
      }
    };
    void load();
    return () => {
      active = false;
    };
  }, [patientId, encounterId]);
  const patient = context?.patient;
  const conditions = useMemo(() => {
    const historical = (context?.previous_encounters ?? []).flatMap((e) => [e.principal_diagnosis, ...e.diagnoses]).filter((v): v is string => Boolean(v));
    const chronic = patient?.chronic_conditions?.split(/[,;\n]+/) ?? [];
    return Array.from(new Set([...chronic, ...historical].map((v) => v.trim()).filter(Boolean))).slice(0, 12);
  }, [context, patient]);
  return (
    <aside className="card-medical p-4 space-y-3 border-l-4 border-l-critical/70 lg:sticky lg:top-3 lg:max-h-[calc(100vh-1.5rem)] lg:overflow-y-auto">
      <div className="flex items-start justify-between gap-2">
        <div><h3 className="font-semibold text-sm flex items-center gap-2"><ShieldAlert className="w-4 h-4 text-critical" /> Patient safety</h3><p className="text-[11px] text-muted-foreground mt-0.5">Only high-value context is shown here.</p></div>
        {loading && <span className="text-[11px] text-muted-foreground">Loading…</span>}
      </div>
      {patient && <section className="rounded-lg border border-border p-3"><p className="font-medium text-sm">{patient.name}</p><p className="text-[11px] text-muted-foreground">{patient.patient_code}</p><div className="mt-2 grid grid-cols-2 gap-2 text-xs"><span>Blood group <b>{patient.blood_group || "—"}</b></span><span>Genotype <b>{patient.genotype || "—"}</b></span></div></section>}
      {patient?.allergies && <section className="rounded-lg border border-critical/40 bg-critical/5 p-3"><div className="flex items-center gap-1.5 font-semibold text-xs text-critical"><AlertTriangle className="w-3.5 h-3.5" /> Allergies / alerts</div><p className="text-xs mt-1 whitespace-pre-wrap">{patient.allergies}</p></section>}
      {context?.recent_vitals?.[0] && <section className="rounded-lg border border-border p-3"><h4 className="text-xs font-semibold flex items-center gap-1.5"><HeartPulse className="w-3.5 h-3.5" /> Latest vitals</h4><div className="mt-2 grid grid-cols-2 gap-2 text-xs"><span>BP <b>{context.recent_vitals[0].systolic ?? "—"}/{context.recent_vitals[0].diastolic ?? "—"}</b></span><span>Pulse <b>{context.recent_vitals[0].pulse_rate ?? "—"}</b></span><span>Temp <b>{context.recent_vitals[0].temperature ?? "—"}</b></span><span>SpO₂ <b>{context.recent_vitals[0].oxygen_saturation ?? "—"}%</b></span></div></section>}
      {<details className="rounded-lg border border-border p-3"><summary className="cursor-pointer text-xs font-semibold">Additional clinical context</summary><div className="mt-3 space-y-3">{conditions.length > 0 && <div><p className="text-xs font-medium mb-1">Conditions</p><div className="flex flex-wrap gap-1.5">{conditions.map((condition) => <span key={condition} className="rounded-full bg-background border border-warning/40 px-2 py-1 text-[11px] font-medium">{condition}</span>)}</div></div>}<BMIContextCard patientId={patientId} /></div></details>}
      <details className="rounded-lg border border-border p-3"><summary className="cursor-pointer text-xs font-semibold flex items-center gap-1.5"><History className="w-3.5 h-3.5 text-primary" /> Previous encounters ({context?.previous_encounters?.length ?? 0})</summary>{!context?.previous_encounters?.length ? <p className="mt-2 text-xs text-muted-foreground">No previous encounters recorded.</p> : <div className="mt-3 space-y-2">{context.previous_encounters.map((item) => <article key={item.id} className="rounded-lg border border-border p-2.5 bg-background/70"><div className="flex justify-between gap-2"><span className="text-[10px] text-muted-foreground">{new Date(item.created_at).toLocaleDateString()}</span><span className="text-[10px] rounded-full bg-muted px-2 py-0.5">{item.status}</span></div><p className="text-xs font-semibold mt-1">{item.principal_diagnosis || item.diagnoses[0] || "Clinical encounter"}</p></article>)}</div>}</details>
    </aside>
  );
}

function encounterAge(createdAt: string) {
  const ageMs = Math.max(0, Date.now() - new Date(createdAt).getTime());
  const minutes = Math.floor(ageMs / 60000);
  if (minutes < 60) return `${minutes}m old`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}h old`;
  return `${Math.floor(hours / 24)}d old`;
}


function QuickActionModal(props: any) {
  const {
    action, selected, diagnoses, quickSearch, setQuickSearch, quickNotes, setQuickNotes, quickPriority,
    setQuickPriority, selectedLabCode, setSelectedLabCode, selectedImaging, setSelectedImaging,
    selectedServiceCode, setSelectedServiceCode, selectedMedication, setSelectedMedication,
    labCatalogue, labPanels, selectedLabPanelId, setSelectedLabPanelId, imagingCatalogue, serviceCatalogue, medicationCatalogue, catalogLoading,
    onClose, addDiagnosis, setPrincipal, newDx, setNewDx, addPrescription,
    med, setMed, dose, setDose, freq, setFreq, duration, setDuration, selectedDiagnosisId,
    setSelectedDiagnosisId, createLabOrder, createImagingOrder, createServiceOrder
  } = props;

  const filteredLabs = labCatalogue.filter((x:any) => `${x.test_code} ${x.test_name}`.toLowerCase().includes(quickSearch.toLowerCase())).slice(0, 30);
  const filteredLabPanels = labPanels.filter((x:any) => `${x.group_code} ${x.group_name}`.toLowerCase().includes(quickSearch.toLowerCase())).slice(0, 20);
  const filteredImaging = imagingCatalogue.filter((x:any) => `${x.service_code} ${x.service_name}`.toLowerCase().includes(quickSearch.toLowerCase())).slice(0, 30);
  const filteredServices = serviceCatalogue.filter((x:any) => `${x.service_code} ${x.service_name} ${x.department ?? ""}`.toLowerCase().includes(quickSearch.toLowerCase())).slice(0, 30);
  const filteredMeds = medicationCatalogue.filter((x:any) => `${x.name} ${x.generic_name ?? ""} ${x.strength ?? ""} ${x.form ?? ""}`.toLowerCase().includes(quickSearch.toLowerCase())).slice(0, 30);

  const title = action === "diagnosis" ? "Add diagnosis" : action === "lab" ? "Order laboratory test" : action === "imaging" ? "Order radiology" : action === "medication" ? "Prescribe medication" : "Order other service";
  return (
    <div className="fixed inset-0 z-[95] bg-slate-950/65 p-3 backdrop-blur-sm sm:p-6" role="dialog" aria-modal="true" aria-labelledby="quick-action-title">
      <div className="mx-auto flex max-h-[92vh] w-full max-w-2xl flex-col overflow-hidden rounded-2xl border border-border bg-background shadow-2xl">
        <div className="flex items-start justify-between gap-3 border-b border-border bg-card p-4">
          <div><p className="text-[10px] font-semibold uppercase tracking-[0.15em] text-primary">Clinical quick action</p><h2 id="quick-action-title" className="mt-1 text-lg font-semibold">{title}</h2><p className="mt-1 text-xs text-muted-foreground">Encounter {selected.id.slice(0, 8).toUpperCase()} · Patient-linked and server-authorized.</p></div>
          <button type="button" onClick={onClose} className="btn-ghost" aria-label="Close quick action"><X className="h-5 w-5" /></button>
        </div>
        <div className="flex-1 overflow-auto p-4 space-y-4">
          {action === "diagnosis" && (
            <>
              <div><label className="mb-1 block text-xs font-semibold">Diagnosis</label><input autoFocus value={newDx} onChange={(e) => setNewDx(e.target.value)} className="input-medical w-full" placeholder="Search or enter diagnosis" /></div>
              <div className="rounded-xl border border-border bg-muted/20 p-3 text-xs text-muted-foreground">New diagnoses are provisional by default. After adding one, use <b>Set principal</b> when it becomes the diagnosis driving treatment.</div>
              {diagnoses.length > 0 && <div className="space-y-2">{diagnoses.map((dx:any) => <div key={dx.id} className="flex items-center justify-between gap-3 rounded-xl border border-border p-3"><span className="text-sm">{dx.diagnosis}</span>{!dx.is_principal && <button type="button" onClick={() => void setPrincipal(dx)} className="btn-ghost text-xs">Set principal</button>}</div>)}</div>}
              <div className="flex justify-end"><button type="button" onClick={() => void addDiagnosis()} className="btn-primary">Add provisional diagnosis</button></div>
            </>
          )}
          {action === "lab" && (
            <>
              <div className="relative"><Search className="absolute left-3 top-3.5 h-4 w-4 text-muted-foreground" /><input autoFocus value={quickSearch} onChange={(e) => setQuickSearch(e.target.value)} className="input-medical w-full pl-9" placeholder="Search individual tests and panels" /></div>
              <div className="space-y-3">
                {catalogLoading ? <p className="text-sm text-muted-foreground">Loading laboratory catalogue…</p> : <>
                  {filteredLabPanels.length > 0 && <section><h3 className="mb-2 text-xs font-semibold uppercase tracking-wide text-primary">Panels · single tariff</h3><div className="grid gap-2">{filteredLabPanels.map((panel:any) => <button type="button" key={panel.id} onClick={() => { setSelectedLabPanelId(panel.id); setSelectedLabCode(""); }} className={`rounded-xl border p-3 text-left ${selectedLabPanelId === panel.id ? "border-primary bg-primary/5" : "border-border"}`}><p className="text-sm font-medium">{panel.group_name} <span className="ml-1 rounded-full bg-primary/10 px-2 py-0.5 text-[10px] text-primary">Panel</span></p><p className="text-[11px] text-muted-foreground">{panel.group_code} · {panel.tests?.length ?? 0} tests · GHS {Number(panel.default_charge).toFixed(2)}</p></button>)}</div></section>}
                  <section><h3 className="mb-2 text-xs font-semibold uppercase tracking-wide text-muted-foreground">Individual tests</h3><div className="grid gap-2">{filteredLabs.map((x:any) => <button type="button" key={x.test_code} onClick={() => { setSelectedLabCode(x.test_code); setSelectedLabPanelId(""); }} className={`rounded-xl border p-3 text-left ${selectedLabCode === x.test_code ? "border-primary bg-primary/5" : "border-border"}`}><p className="text-sm font-medium">{x.test_name}</p><p className="text-[11px] text-muted-foreground">{x.test_code} · {x.category ?? "General"}</p></button>)}</div></section>
                </>}
              </div>
              <div className="grid gap-3 sm:grid-cols-2"><select value={quickPriority} onChange={(e) => setQuickPriority(e.target.value)} className="input-medical"><option value="routine">Routine</option><option value="urgent">Urgent</option><option value="stat">STAT</option></select><textarea value={quickNotes} onChange={(e) => setQuickNotes(e.target.value)} className="input-medical sm:col-span-2" rows={3} placeholder={diagnoses.find((d:any) => d.is_principal)?.diagnosis ? `Clinical indication / notes · context: ${diagnoses.find((d:any) => d.is_principal)?.diagnosis}` : "Clinical indication / notes"} /></div>
              <div className="flex justify-end"><button type="button" onClick={() => void createLabOrder()} className="btn-primary">Add laboratory order</button></div>
            </>
          )}
          {action === "imaging" && (
            <>
              <div className="relative"><Search className="absolute left-3 top-3.5 h-4 w-4 text-muted-foreground" /><input autoFocus value={quickSearch} onChange={(e) => setQuickSearch(e.target.value)} className="input-medical w-full pl-9" placeholder="Search imaging services" /></div>
              <div className="grid gap-2">{catalogLoading ? <p className="text-sm text-muted-foreground">Loading imaging catalogue…</p> : filteredImaging.map((x:any) => <button type="button" key={x.service_code} onClick={() => setSelectedImaging((v:any) => ({ ...v, study: x.service_name, modality: x.service_code || "X-Ray" }))} className={`rounded-xl border p-3 text-left ${selectedImaging.study === x.service_name ? "border-primary bg-primary/5" : "border-border"}`}><p className="text-sm font-medium">{x.service_name}</p><p className="text-[11px] text-muted-foreground">{x.service_code} · {x.department ?? "Imaging"}</p></button>)}</div>
              <div className="grid gap-3 sm:grid-cols-2"><input value={selectedImaging.bodySite} onChange={(e) => setSelectedImaging((v:any) => ({ ...v, bodySite: e.target.value }))} className="input-medical" placeholder="Body site (optional)" /><select value={quickPriority} onChange={(e) => setQuickPriority(e.target.value)} className="input-medical"><option value="routine">Routine</option><option value="urgent">Urgent</option><option value="stat">STAT</option></select><textarea value={quickNotes} onChange={(e) => setQuickNotes(e.target.value)} className="input-medical sm:col-span-2" rows={3} placeholder="Clinical indication / notes" /></div>
              <div className="flex justify-end"><button type="button" onClick={() => void createImagingOrder()} className="btn-primary">Add radiology order</button></div>
            </>
          )}
          {action === "medication" && (
            <form onSubmit={addPrescription} className="space-y-3">
              <div className="rounded-lg border border-border bg-muted/30 px-3 py-2"><p className="text-xs font-semibold">Principal diagnosis</p><p className="mt-1 text-sm">{diagnoses.find((dx:any) => dx.is_principal)?.diagnosis ?? "No principal diagnosis recorded"}</p><p className="mt-1 text-[11px] text-muted-foreground">Prescriptions are linked to the encounter's documented principal diagnosis automatically.</p></div>
              <div className="relative"><Search className="absolute left-3 top-3.5 h-4 w-4 text-muted-foreground" /><input value={quickSearch} onChange={(e) => setQuickSearch(e.target.value)} className="input-medical w-full pl-9" placeholder="Search medication catalogue" /></div>
              <div className="grid max-h-52 gap-2 overflow-y-auto">{catalogLoading ? <p className="text-sm text-muted-foreground">Loading medication catalogue…</p> : filteredMeds.map((x:any) => <button type="button" key={x.id} onClick={() => { setSelectedMedication(x.name); setMed(x.name); }} className={`rounded-xl border p-3 text-left ${selectedMedication === x.name ? "border-primary bg-primary/5" : "border-border"}`}><p className="text-sm font-medium">{x.name}</p><p className="text-[11px] text-muted-foreground">{[x.generic_name, x.strength, x.form].filter(Boolean).join(" · ") || "Catalogue item"}</p></button>)}</div>
              <div className="grid gap-3 sm:grid-cols-2"><input value={dose} onChange={(e) => setDose(e.target.value)} className="input-medical" placeholder="Dose" required /><input value={freq} onChange={(e) => setFreq(e.target.value)} className="input-medical" placeholder="Frequency (BD, TDS…)" required /><input value={duration} onChange={(e) => setDuration(e.target.value)} className="input-medical sm:col-span-2" placeholder="Duration" /></div>
              <div className="flex justify-end"><button type="submit" disabled={!diagnoses.some((dx:any) => dx.is_principal) || !med.trim()} className="btn-primary">Add prescription</button></div>
            </form>
          )}
          {action === "service" && (
            <>
              <div className="relative"><Search className="absolute left-3 top-3.5 h-4 w-4 text-muted-foreground" /><input autoFocus value={quickSearch} onChange={(e) => setQuickSearch(e.target.value)} className="input-medical w-full pl-9" placeholder="Search active services" /></div>
              <div className="grid gap-2">{catalogLoading ? <p className="text-sm text-muted-foreground">Loading service catalogue…</p> : filteredServices.map((x:any) => <button type="button" key={x.service_code} onClick={() => setSelectedServiceCode(x.service_code)} className={`rounded-xl border p-3 text-left ${selectedServiceCode === x.service_code ? "border-primary bg-primary/5" : "border-border"}`}><p className="text-sm font-medium">{x.service_name}</p><p className="text-[11px] text-muted-foreground">{x.service_code} · {x.department ?? "Clinical service"}</p></button>)}</div>
              <textarea value={quickNotes} onChange={(e) => setQuickNotes(e.target.value)} className="input-medical w-full" rows={3} placeholder="Clinical notes / reason for service" />
              <div className="flex justify-end"><button type="button" onClick={() => void createServiceOrder()} className="btn-primary">Add service order</button></div>
            </>
          )}
        </div>
      </div>
    </div>
  );
}

export default function Encounters() {
  const [searchParams, setSearchParams] = useSearchParams();
  const { encounterId: routeEncounterId } = useParams<{ encounterId: string }>();
  const navigate = useNavigate();
  const { user } = useAuth();
  const [patients, setPatients] = useState<Patient[]>([]);
  const [clinicians, setClinicians] = useState<Clinician[]>([]);
  const [encounters, setEncounters] = useState<Encounter[]>([]);
  const [selected, setSelected] = useState<Encounter | null>(null);
  const [isHistoryOpen, setIsHistoryOpen] = useState(false);
  const [isNewEncounterOpen, setIsNewEncounterOpen] = useState(false);
  const [principalRequiredError, setPrincipalRequiredError] = useState(false);
  const [admitting, setAdmitting] = useState(false);
  const [diagnoses, setDiagnoses] = useState<Diagnosis[]>([]);
  const [prescriptions, setPrescriptions] = useState<Prescription[]>([]);
  const [labOrders, setLabOrders] = useState<LabOrder[]>([]);
  const [imagingOrders, setImagingOrders] = useState<ImagingOrder[]>([]);
  const [serviceOrders, setServiceOrders] = useState<ServiceOrder[]>([]);
  const [patientId, setPatientId] = useState(searchParams.get("patient") || "");
  const [patientSearch, setPatientSearch] = useState("");
  const [symptoms, setSymptoms] = useState("");
  const [clerking, setClerking] = useState("");
  const [draftSymptoms, setDraftSymptoms] = useState("");
  const [draftClerking, setDraftClerking] = useState("");
  const [draftTreatmentPlan, setDraftTreatmentPlan] = useState("");
  const [latestVitals, setLatestVitals] = useState<ClinicalContext["recent_vitals"]>([]);
  const [draftSaving, setDraftSaving] = useState(false);
  const [draftSaveState, setDraftSaveState] = useState<"saved" | "pending" | "saving" | "error">("saved");
  const hydratedEncounterRef = useRef<string | null>(null);
  const persistedDraftRef = useRef<string | null>(null);
  const attemptedDraftRef = useRef<string | null>(null);
  const savingDraftRef = useRef(false);
  const treatmentDocumentationRef = useRef<HTMLElement | null>(null);
  const treatmentPlanInputRef = useRef<HTMLTextAreaElement | null>(null);
  const treatmentPlanHeadingRef = useRef<HTMLHeadingElement | null>(null);
  const [newDx, setNewDx] = useState("");
  const [med, setMed] = useState("");
  const [dose, setDose] = useState("");
  const [freq, setFreq] = useState("");
  const [duration, setDuration] = useState("");
  const [selectedDiagnosisId, setSelectedDiagnosisId] = useState("");
  const [amending, setAmending] = useState(false);
  const [amendmentReason, setAmendmentReason] = useState("");
  const [amendmentBusy, setAmendmentBusy] = useState(false);
  const [amendmentSymptoms, setAmendmentSymptoms] = useState("");
  const [amendmentClerking, setAmendmentClerking] = useState("");
  const [amendmentPrincipal, setAmendmentPrincipal] = useState("");
  const [amendmentPlan, setAmendmentPlan] = useState("");
  const [versionHistory, setVersionHistory] = useState<any[]>([]);
  const [auditHistory, setAuditHistory] = useState<any[]>([]);
  const [historyLoading, setHistoryLoading] = useState(false);
  const [showVersionHistory, setShowVersionHistory] = useState(false);
  type QuickAction = "diagnosis" | "lab" | "imaging" | "medication" | "service" | null;
  const [quickAction, setQuickAction] = useState<QuickAction>(null);
  const [quickSearch, setQuickSearch] = useState("");
  const [quickNotes, setQuickNotes] = useState("");
  const [quickPriority, setQuickPriority] = useState("routine");
  const [selectedLabCode, setSelectedLabCode] = useState("");
  const [selectedLabPanelId, setSelectedLabPanelId] = useState("");
  const [selectedImaging, setSelectedImaging] = useState({ modality: "X-Ray", study: "", bodySite: "" });
  const [selectedServiceCode, setSelectedServiceCode] = useState("");
  const [selectedMedication, setSelectedMedication] = useState("");
  const [labCatalogue, setLabCatalogue] = useState<Array<{ test_code: string; test_name: string; category?: string | null }>>([]);
  const [labPanels, setLabPanels] = useState<Array<{ id: string; group_name: string; group_code: string; default_charge: number; tests: Array<{ id: string; test_name: string }> }>>([]);
  const [imagingCatalogue, setImagingCatalogue] = useState<Array<{ service_code: string; service_name: string; department?: string | null }>>([]);
  const [serviceCatalogue, setServiceCatalogue] = useState<Array<{ service_code: string; service_name: string; department?: string | null }>>([]);
  const [medicationCatalogue, setMedicationCatalogue] = useState<Array<{ id: string; name: string; generic_name?: string | null; strength?: string | null; form?: string | null }>>([]);
  const [catalogLoading, setCatalogLoading] = useState(false);
  const [loading, setLoading] = useState(false);
  const [lastUpdated, setLastUpdated] = useState<Date | null>(null);
  const [filterName, setFilterName] = useState("");
  const [filterEncounterId, setFilterEncounterId] = useState("");
  const [filterPractitioner, setFilterPractitioner] = useState("");
  const [filterStatus, setFilterStatus] = useState("all");
  const [filterFrom, setFilterFrom] = useState("");
  const [filterTo, setFilterTo] = useState("");
  const [appliedFilters, setAppliedFilters] = useState({ name: "", encounterId: "", practitioner: "", status: "all", from: "", to: "" });
  const activePatientId = selected?.patient_id || patientId;
  const isStandaloneEncounter = Boolean(routeEncounterId);
  const focusTreatment = searchParams.get("focus") === "treatment";
  const canUseQuickActions = Boolean(user?.roles?.some((role) => ["practitioner", "nurse", "midwife", "specialist_nurse"].includes(role)));

  const loadAll = useCallback(async () => {
    setLoading(true);
    try {
      const [{ data: encs, error: encounterError }, patientDirectory, { data: staff }] = await Promise.all([
        db.rpc("get_encounter_worklist", { _limit: 50 }),
        searchPatientDirectory("", 1000),
        db.rpc("get_appointment_clinicians", {}),
      ]);
      if (patientDirectory.error) {
        toast({ title: "Patient directory unavailable", description: patientDirectory.error.message, variant: "destructive" });
      } else {
        const directoryPatients = (patientDirectory.data ?? []) as StaffPatient[];
        setPatients(directoryPatients.map((p) => ({
          id: p.id,
          first_name: p.first_name,
          last_name: p.last_name,
          patient_code: p.patient_code,
        })));
      }
      if (encounterError) {
        toast({ title: "Encounter list unavailable", description: encounterError.message, variant: "destructive" });
      } else {
        setEncounters((encs ?? []) as Encounter[]);
        setLastUpdated(new Date());
      }
      setClinicians((staff ?? []) as Clinician[]);
    } catch (loadError) {
      toast({
        title: "Encounter workspace unavailable",
        description: loadError instanceof Error ? loadError.message : "Unable to load encounters right now. Existing results have been retained.",
        variant: "destructive",
      });
    } finally {
      setLoading(false);
    }
  }, []);

  const loadDetails = async (id: string) => {
    const [{ data: dx }, { data: rx }, { data: labs }, { data: imaging }, { data: services }] = await Promise.all([
      supabase.from("diagnoses").select("id, encounter_id, diagnosis, is_principal").eq("encounter_id", id),
      supabase.from("prescriptions").select("id, encounter_id, medication, dosage, frequency, duration, status, diagnosis_id").eq("encounter_id", id).order("created_at", { ascending: false }),
      supabase.from("lab_orders").select("id,test_name,status,priority,created_at").eq("encounter_id", id).order("created_at", { ascending: false }).limit(30),
      supabase.from("imaging_orders").select("id,modality,study_name,status,priority,created_at").eq("encounter_id", id).order("created_at", { ascending: false }).limit(30),
      supabase.from("service_orders").select("id,service_name,department,status,payment_required,created_at").eq("encounter_id", id).order("created_at", { ascending: false }).limit(30),
    ]);
    setDiagnoses((dx ?? []) as Diagnosis[]);
    setPrescriptions((rx ?? []) as Prescription[]);
    setLabOrders((labs ?? []) as LabOrder[]);
    setImagingOrders((imaging ?? []) as ImagingOrder[]);
    setServiceOrders((services ?? []) as ServiceOrder[]);
  };

  useEffect(() => {
    if (searchParams.has('specialty')) setIsNewEncounterOpen(true);
  }, [searchParams]);

  useEffect(() => {
    void loadAll();
    const channel = supabase.channel(`encounter-history-${user?.id ?? "anonymous"}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "encounters" }, () => { void loadAll(); })
      .subscribe((status) => {
        if (status === "CHANNEL_ERROR") toast({ title: "Live encounter updates unavailable", description: "Use Refresh to synchronize the list.", variant: "destructive" });
      });
    return () => { void supabase.removeChannel(channel); };
  }, [loadAll, user?.id]);
  useEffect(() => {
    const id = routeEncounterId || searchParams.get("encounter");
    const p = searchParams.get("patient");
    if (p) setPatientId(p);
    if (id) {
      const found = encounters.find((e) => e.id === id);
      if (found) {
        setSelected(found);
        setPatientId(found.patient_id);
        setIsHistoryOpen(false);
      }
    }
  }, [routeEncounterId, searchParams, encounters]);
  useEffect(() => {
    if (!selected || !focusTreatment) return;
    const frame = window.requestAnimationFrame(() => {
      treatmentDocumentationRef.current?.scrollIntoView({ block: "center", behavior: "smooth" });
      if (selected.status !== "completed" && treatmentPlanInputRef.current) {
        treatmentPlanInputRef.current.focus();
      } else {
        treatmentPlanHeadingRef.current?.focus();
      }
    });
    return () => window.cancelAnimationFrame(frame);
  }, [selected, focusTreatment]);
  useEffect(() => {
    if (!selected) {
      hydratedEncounterRef.current = null;
      persistedDraftRef.current = null;
      attemptedDraftRef.current = null;
      setDraftSaveState("saved");
      return;
    }
    if (hydratedEncounterRef.current !== selected.id) {
      const initialDraft = JSON.stringify([
        selected.symptoms ?? "",
        selected.clerking_notes ?? "",
        selected.treatment_plan ?? "",
      ]);
      hydratedEncounterRef.current = selected.id;
      persistedDraftRef.current = initialDraft;
      attemptedDraftRef.current = null;
      setDraftSymptoms(selected.symptoms ?? "");
      setDraftClerking(selected.clerking_notes ?? "");
      setDraftTreatmentPlan(selected.treatment_plan ?? "");
      setDraftSaveState("saved");
    }
    void loadDetails(selected.id);
    void db.rpc("get_encounter_clinical_context", { _patient_id: selected.patient_id, _encounter_id: selected.id }).then(({ data, error }: any) => {
      if (error) return;
      setLatestVitals(((data?.recent_vitals ?? []) as ClinicalContext["recent_vitals"]).slice(0, 1));
    });
  }, [selected]);

  useEffect(() => {
    if (!quickAction || !selected) return;
    let active = true;
    const loadCatalogue = async () => {
      setCatalogLoading(true);
      try {
        if (quickAction === "lab") {
          const [{ data, error }, panelResult] = await Promise.all([
            db.from("lab_test_catalogue").select("test_code,test_name,category").eq("active", true).order("test_name").limit(100),
            db.rpc("get_laboratory_test_groups", { _include_inactive: false }),
          ]);
          if (error) throw error;
          if (active) {
            setLabCatalogue((data ?? []) as typeof labCatalogue);
            setLabPanels((panelResult.data ?? []) as typeof labPanels);
            if (panelResult.error && !isMissingLaboratoryPanelFunction(panelResult.error)) throw panelResult.error;
            if (panelResult.error) {
              console.error("[encounters] get_laboratory_test_groups RPC is unavailable:", panelResult.error);
              toast({ title: "Laboratory panels unavailable", description: databaseFeatureUpdatingMessage });
            }
          }
        } else if (quickAction === "imaging") {
          const { data, error } = await db.from("service_tariffs").select("service_code,service_name,department").eq("active", true).ilike("department", "imaging").order("service_name").limit(100);
          if (error) throw error;
          if (active) setImagingCatalogue((data ?? []) as typeof imagingCatalogue);
        } else if (quickAction === "service") {
          const { data, error } = await db.from("service_tariffs").select("service_code,service_name,department").eq("active", true).not("department", "ilike", "imaging").order("service_name").limit(100);
          if (error) throw error;
          if (active) setServiceCatalogue((data ?? []) as typeof serviceCatalogue);
        } else if (quickAction === "medication") {
          const { data, error } = await db.from("medication_catalogue").select("id,name,generic_name,strength,form").eq("active", true).order("name").limit(100);
          if (error) throw error;
          if (active) setMedicationCatalogue((data ?? []) as typeof medicationCatalogue);
        }
      } catch (error) {
        if (active) toast({
          title: "Catalogue unavailable",
          description: isNetworkFetchError(error)
            ? laboratoryNetworkUnavailableMessage
            : error instanceof Error ? error.message : String(error),
          variant: "destructive",
        });
      } finally {
        if (active) setCatalogLoading(false);
      }
    };
    void loadCatalogue();
    return () => { active = false; };
  }, [quickAction, selected]);

  const loadHistory = async (encounterId: string) => {
    setHistoryLoading(true);
    const [{ data: versions, error: versionError }, auditResult] = await Promise.all([
      supabase.from("document_versions").select("id,entity_type,entity_id,version_no,action,snapshot,changed_by,changed_at").eq("entity_type", "encounter").eq("entity_id", encounterId).order("version_no", { ascending: false }),
      user?.roles?.includes("admin")
        ? supabase.from("system_audit_log").select("id,actor_id,action,module,entity_type,entity_id,severity,metadata,created_at").eq("entity_type", "encounter").eq("entity_id", encounterId).order("created_at", { ascending: false }).limit(50)
        : Promise.resolve({ data: [], error: null }),
    ]);
    const audits = auditResult.data;
    const auditError = auditResult.error;
    setHistoryLoading(false);
    if (versionError || auditError) {
      toast({ title: "History unavailable", description: versionError?.message ?? auditError?.message, variant: "destructive" });
      return;
    }
    setVersionHistory(versions ?? []);
    setAuditHistory(audits ?? []);
    setShowVersionHistory(true);
  };

  const createEncounter = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!patientId) return toast({ title: "Select a patient", variant: "destructive" });
    const { data, error } = await db.rpc("create_encounter_workflow", { _patient_id: patientId, _symptoms: symptoms || null, _clerking_notes: clerking || null });
    if (error) return toast({ title: "Encounter creation failed", description: error.message, variant: "destructive" });
    setSymptoms("");
    setClerking("");
    setIsNewEncounterOpen(false);
    setSelected(data as Encounter);
    setIsHistoryOpen(false);
    void loadAll();
  };

  const saveDraft = useCallback(async (notify = false) => {
    if (!selected || selected.status === "completed" || savingDraftRef.current) return false;
    const encounterId = selected.id;
    const draftValues = [draftSymptoms, draftClerking, draftTreatmentPlan];
    const draftKey = JSON.stringify(draftValues);
    if (!notify && draftKey === persistedDraftRef.current) {
      setDraftSaveState("saved");
      return true;
    }
    if (!notify && draftKey === attemptedDraftRef.current) return false;
    savingDraftRef.current = true;
    setDraftSaving(true);
    setDraftSaveState("saving");
    try {
      const { data, error } = await db.rpc("update_encounter_draft_workflow", {
        _encounter_id: selected.id,
        _symptoms: draftSymptoms || null,
        _clerking_notes: draftClerking || null,
        _treatment_plan: draftTreatmentPlan || null,
      });
      if (error) {
        if (hydratedEncounterRef.current === encounterId) {
          attemptedDraftRef.current = draftKey;
          setDraftSaveState("error");
        }
        toast({ title: "Encounter autosave failed", description: error.message, variant: "destructive" });
        return false;
      }
      const updated = data as Encounter;
      setEncounters((current) => current.map((item) => item.id === updated.id ? updated : item));
      if (hydratedEncounterRef.current === encounterId) {
        persistedDraftRef.current = draftKey;
        attemptedDraftRef.current = null;
        setSelected(updated);
        setDraftSaveState("saved");
      }
      if (notify) toast({ title: "Encounter draft saved", description: "The clerking and treatment-plan changes are now persisted to this encounter." });
      return true;
    } catch (error) {
      if (hydratedEncounterRef.current === encounterId) {
        attemptedDraftRef.current = draftKey;
        setDraftSaveState("error");
      }
      toast({
        title: "Encounter autosave failed",
        description: error instanceof Error ? error.message : "The server could not confirm that your changes were saved.",
        variant: "destructive",
      });
      return false;
    } finally {
      savingDraftRef.current = false;
      setDraftSaving(false);
    }
  }, [selected, draftSymptoms, draftClerking, draftTreatmentPlan]);

  useEffect(() => {
    if (!selected || selected.status === "completed" || hydratedEncounterRef.current !== selected.id) return;
    const draftKey = JSON.stringify([draftSymptoms, draftClerking, draftTreatmentPlan]);
    if (draftKey === persistedDraftRef.current) {
      setDraftSaveState("saved");
      return;
    }
    if (draftSaving || draftKey === attemptedDraftRef.current) return;
    setDraftSaveState("pending");
    const timer = window.setTimeout(() => {
      void saveDraft();
    }, 700);
    return () => window.clearTimeout(timer);
  }, [selected, draftSymptoms, draftClerking, draftTreatmentPlan, draftSaving, saveDraft]);

  useEffect(() => {
    const saveWhenHidden = () => {
      if (document.visibilityState !== "hidden") return;
      void saveDraft();
    };
    document.addEventListener("visibilitychange", saveWhenHidden);
    return () => document.removeEventListener("visibilitychange", saveWhenHidden);
  }, [saveDraft]);

  const addDiagnosis = async () => {
    if (!selected || !newDx.trim()) return toast({ title: "Enter a diagnosis", description: "Document a provisional diagnosis before adding it.", variant: "destructive" });
    const { error } = await db.rpc("add_encounter_diagnosis", { _encounter_id: selected.id, _diagnosis: newDx.trim(), _icd_code: null });
    if (error) return toast({ title: "Diagnosis failed", description: error.message, variant: "destructive" });
    setNewDx("");
    void loadDetails(selected.id);
  };

  const setPrincipal = async (dx: Diagnosis) => {
    if (!selected) return;
    const { data, error } = await db.rpc("set_principal_diagnosis", { _encounter_id: selected.id, _diagnosis_id: dx.id });
    if (error) return toast({ title: "Principal diagnosis failed", description: error.message, variant: "destructive" });
    setSelected({ ...selected, principal_diagnosis: data?.diagnosis ?? dx.diagnosis });
    setPrincipalRequiredError(false);
    void loadDetails(selected.id);
  };

  const removeDiagnosis = async (id: string) => {
    if (!selected) return;
    const { error } = await db.rpc("remove_encounter_diagnosis", { _diagnosis_id: id });
    if (error) return toast({ title: "Diagnosis removal failed", description: error.message, variant: "destructive" });
    void loadDetails(selected.id);
  };

  const addPrescription = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!selected || !med.trim()) return;
    const principalDiagnosis = diagnoses.find((dx) => dx.is_principal);
    if (!principalDiagnosis) return toast({ title: "Principal diagnosis required", description: "Record and mark the encounter's principal diagnosis before prescribing.", variant: "destructive" });
    const { error } = await db.rpc("create_encounter_prescription", { _encounter_id: selected.id, _medication: med.trim(), _dosage: dose || null, _frequency: freq || null, _duration: duration || null, _diagnosis_id: principalDiagnosis.id });
    if (error) return toast({ title: "Prescription failed", description: error.message, variant: "destructive" });
    setMed("");
    setDose("");
    setFreq("");
    setDuration("");
    setSelectedDiagnosisId("");
    void loadDetails(selected.id);
  };

  const admitEncounter = async () => {
    if (!selected || admitting) return;
    const reason = window.prompt("Admission reason", selected.principal_diagnosis || "Clinical admission");
    if (reason === null) return;
    const ward = window.prompt("Ward (optional)", "") ?? "";
    setAdmitting(true);
    const { data, error } = await db.rpc("admit_encounter_workflow", { _encounter_id: selected.id, _reason: reason.trim() || "Clinical admission", _ward: ward.trim() || null, _emergency_override: true });
    setAdmitting(false);
    if (error) return toast({ title: "Admission failed", description: error.message, variant: "destructive" });
    toast({ title: data?.override ? "Emergency admission activated" : "Patient admitted", description: data?.override ? "Eligible pending services were released for emergency treatment before deposit." : "The admission has been recorded." });
    setSelected({ ...selected, admission_id: data?.admission_id ?? selected.admission_id });
    void loadAll();
  };

  const submitEncounter = async () => {
    if (!selected) return;
    if (!diagnoses.some((diagnosis) => diagnosis.is_principal)) {
      setPrincipalRequiredError(true);
      toast({ title: "Principal diagnosis required", description: "Select a provisional diagnosis and mark it as Principal before finalizing this encounter.", variant: "destructive" });
      return;
    }
    setPrincipalRequiredError(false);
    const { data, error } = await db.rpc("submit_encounter_workflow", { _encounter_id: selected.id, _specialty: null, _appointment_date: null, _referral_reason: null });
    if (error) return toast({ title: "Encounter submission failed", description: error.message, variant: "destructive" });
    setSelected({ ...selected, status: "completed", submitted_at: new Date().toISOString(), version_no: data?.version_no ?? selected.version_no ?? 1 });
    toast({ title: "Encounter submitted", description: "The final clinical document has been locked and versioned." });
    void loadAll();
  };

  const beginAmendment = () => {
    if (!selected || selected.status !== "completed") return;
    setAmendmentSymptoms(selected.symptoms ?? "");
    setAmendmentClerking(selected.clerking_notes ?? "");
    setAmendmentPrincipal(selected.principal_diagnosis ?? "");
    setAmendmentPlan(selected.treatment_plan ?? "");
    setAmendmentReason("");
    setAmending(true);
  };

  const saveAmendment = async () => {
    if (!selected || !amendmentReason.trim() || amendmentBusy) return;
    setAmendmentBusy(true);
    const { data, error } = await db.rpc("amend_encounter_workflow", {
      _encounter_id: selected.id,
      _symptoms: amendmentSymptoms || null,
      _clerking_notes: amendmentClerking || null,
      _principal_diagnosis: amendmentPrincipal || null,
      _treatment_plan: amendmentPlan || null,
      _reason: amendmentReason.trim(),
    });
    setAmendmentBusy(false);
    if (error) return toast({ title: "Amendment failed", description: error.message, variant: "destructive" });
    setSelected({ ...selected, symptoms: amendmentSymptoms || null, clerking_notes: amendmentClerking || null, principal_diagnosis: amendmentPrincipal || null, treatment_plan: amendmentPlan || null, version_no: data?.version_no ?? (selected.version_no ?? 1) + 1 });
    setAmending(false);
    toast({ title: "Encounter amended", description: "The previous finalized version remains preserved in the audit history." });
    void loadAll();
  };

  const selectEncounter = (item: Encounter) => {
    setSelected(item);
    setIsHistoryOpen(false);
    setSearchParams({ patient: item.patient_id, encounter: item.id });
  };

  const closeSelectedEncounter = () => {
    setSelected(null);
    if (isStandaloneEncounter) navigate("/encounters", { replace: true });
    else setSearchParams({});
  };

  const filteredPatients = useMemo(() => {
    const q = patientSearch.trim().toLowerCase();
    if (!q) return patients;
    return patients.filter((p) => `${p.first_name} ${p.last_name} ${p.patient_code}`.toLowerCase().includes(q));
  }, [patientSearch, patients]);
  const draftCount = encounters.filter((item) => item.status !== "completed").length;
  const completedCount = encounters.filter((item) => item.status === "completed").length;
  const admittedCount = encounters.filter((item) => Boolean(item.admission_id)).length;
  const todayCount = encounters.filter((item) => new Date(item.created_at).toDateString() === new Date().toDateString()).length;
  const visibleEncounters = useMemo(() => {
    const nameQuery = appliedFilters.name.trim().toLowerCase();
    const encounterQuery = appliedFilters.encounterId.trim().toLowerCase();
    const practitionerQuery = appliedFilters.practitioner.trim().toLowerCase();
    const isPrivileged = user?.roles?.some((role) => ["admin", "it_admin", "system_superuser"].includes(role)) ?? false;
    const isClinician = Boolean(user?.roles?.includes("practitioner")) && !isPrivileged;
    return encounters.filter((item) => {
      // Keep the clinician's default worklist limited to encounters assigned to them.
      if (isClinician && item.practitioner_id !== user?.id) return false;
      const patient = patients.find((candidate) => candidate.id === item.patient_id);
      const patientName = `${patient?.first_name ?? ""} ${patient?.last_name ?? ""}`.toLowerCase();
      if (nameQuery && !patientName.includes(nameQuery)) return false;
      if (encounterQuery && !item.id.toLowerCase().includes(encounterQuery)) return false;
      const practitionerName = item.practitioner_id === user?.id ? "you" : item.practitioner_id ? "assigned clinician" : "unassigned";
      if (practitionerQuery && !practitionerName.includes(practitionerQuery)) return false;
      if (appliedFilters.status !== "all") {
        const status = item.version_no && item.version_no > 1 ? "amended" : item.status === "completed" ? "closed" : item.admission_id ? "active" : "draft";
        if (status !== appliedFilters.status) return false;
      }
      const date = new Date(item.created_at).getTime();
      if (appliedFilters.from && date < new Date(`${appliedFilters.from}T00:00:00`).getTime()) return false;
      if (appliedFilters.to && date > new Date(`${appliedFilters.to}T23:59:59.999`).getTime()) return false;
      return true;
    });
  }, [appliedFilters, encounters, patients, user?.id, user?.roles]); 
  const clinicianMap = useMemo(() => new Map(clinicians.map((clinician) => [clinician.id, clinician])), [clinicians]);
  const encounterColumns: WorklistColumn<Encounter>[] = [
    { key: "reference", label: "Encounter ID", required: true, sortValue: (item) => item.id, render: (item) => <span className="font-mono text-xs text-muted-foreground" title={item.id}>{item.id.slice(0, 8).toUpperCase()}</span> },
    { key: "patient", label: "Patient name", required: true, sortValue: (item) => patients.find((p) => p.id === item.patient_id)?.last_name ?? "", render: (item) => {
      const patient = patients.find((p) => p.id === item.patient_id);
      return <div className="min-w-0"><p className="font-semibold text-foreground">{patient ? `${patient.first_name} ${patient.last_name}` : "Patient record"}</p><p className="mt-0.5 max-w-[220px] truncate text-xs text-muted-foreground">{patient?.patient_code ?? item.patient_id}</p></div>;
    }},
    { key: "consultation", label: "Consultation type", required: true, sortValue: (item) => item.encounter_type ?? "consultation", render: (item) => <span className="capitalize">{(item.encounter_type ?? "consultation").replace(/_/g, " ")}</span> },
    { key: "clinician", label: "Clinician name", required: true, sortValue: (item) => item.practitioner_id === user?.id ? "You" : item.practitioner_id ? `${clinicianMap.get(item.practitioner_id)?.last_name ?? ""} ${clinicianMap.get(item.practitioner_id)?.first_name ?? ""}` : "Unassigned", render: (item) => { const clinician = item.practitioner_id ? clinicianMap.get(item.practitioner_id) : null; return <span className="text-muted-foreground">{item.practitioner_id === user?.id ? "You" : clinician ? `${clinician.first_name ?? ""} ${clinician.last_name ?? ""}`.trim() || "Assigned clinician" : item.practitioner_id ? "Assigned clinician" : "Unassigned"}</span>; } },
    { key: "date", label: "Encounter date & time", required: true, sortValue: (item) => new Date(item.created_at).getTime(), render: (item) => <span className="whitespace-nowrap">{new Date(item.created_at).toLocaleString([], { dateStyle: "medium", timeStyle: "short" })}</span> },
    { key: "timestamp", label: "Timestamp / last modified", required: true, sortValue: (item) => new Date(item.updated_at ?? item.submitted_at ?? item.created_at).getTime(), render: (item) => <span className="whitespace-nowrap text-xs text-muted-foreground">{new Date(item.updated_at ?? item.submitted_at ?? item.created_at).toLocaleString([], { dateStyle: "medium", timeStyle: "short" })}</span> },
    { key: "status", label: "Status", required: true, sortValue: (item) => item.status, render: (item) => {
      const status = item.version_no && item.version_no > 1 ? "Amended" : item.status === "completed" ? "Submitted" : item.admission_id ? "Admitted" : "Draft / in progress";
      const tone = status === "Submitted" ? "bg-success/10 text-success" : status === "Amended" ? "bg-warning/10 text-warning" : status === "Admitted" ? "bg-primary/10 text-primary" : "bg-muted text-muted-foreground";
      return <span className={`inline-flex items-center rounded-full px-2.5 py-1 text-[11px] font-semibold ${tone}`}>{status}</span>;
    }},
    { key: "diagnosis", label: "Diagnosis", defaultVisible: false, sortValue: (item) => item.principal_diagnosis ?? "", render: (item) => <span className="max-w-[240px] truncate">{item.principal_diagnosis || "Not assigned"}</span> },
    { key: "admission", label: "Admission status", defaultVisible: false, sortValue: (item) => item.admission_id ? "IPD" : "OPD", render: (item) => <span className={item.admission_id ? "text-primary font-medium" : "text-muted-foreground"}>{item.admission_id ? "IPD" : "OPD"}</span> },
    { key: "notes", label: "Clinical notes", defaultVisible: false, sortValue: (item) => [item.symptoms, item.clerking_notes, item.treatment_plan].filter((value) => Boolean(value?.trim())).length, render: (item) => <span className="inline-flex min-w-7 justify-center rounded-full bg-muted px-2 py-1 text-xs">{[item.symptoms, item.clerking_notes, item.treatment_plan].filter((value) => Boolean(value?.trim())).length} fields</span> },
  ];
  const encounterFilters: WorklistFilter[] = [
    { key: "name", label: "Patient name", value: filterName, onChange: setFilterName, placeholder: "Search patient name" },
    { key: "encounter", label: "Encounter ID", value: filterEncounterId, onChange: setFilterEncounterId, placeholder: "Search encounter reference" },
    { key: "practitioner", label: "Practitioner", value: filterPractitioner, onChange: setFilterPractitioner, placeholder: "You / assigned / unassigned" },
    { key: "status", label: "Encounter status", value: filterStatus, onChange: setFilterStatus, options: [{ value: "all", label: "All statuses" }, { value: "active", label: "Active / admitted" }, { value: "closed", label: "Closed" }, { value: "amended", label: "Amended" }, { value: "draft", label: "Draft" }] },
    { key: "from", label: "From date", value: filterFrom, onChange: setFilterFrom, type: "date" },
    { key: "to", label: "To date", value: filterTo, onChange: setFilterTo, type: "date" },
  ];
  const applyEncounterFilters = () => setAppliedFilters({ name: filterName, encounterId: filterEncounterId, practitioner: filterPractitioner, status: filterStatus, from: filterFrom, to: filterTo });
  const resetEncounterFilters = () => {
    setFilterName(""); setFilterEncounterId(""); setFilterPractitioner(""); setFilterStatus("all"); setFilterFrom(""); setFilterTo("");
    setAppliedFilters({ name: "", encounterId: "", practitioner: "", status: "all", from: "", to: "" });
  };

  return (
    <div className="space-y-6 animate-fade-in">
      {!isStandaloneEncounter && (
      <OperationalWorklistShell
        icon={Stethoscope}
        eyebrow="Patient Care · Clinical encounters"
        title="Encounter Workspace"
        description="Review recent clinical encounters, start a new draft, and open the complete auditable encounter document without leaving the clinical workflow."
        actions={(
          <>
            <RefreshButton onClick={() => void loadAll()} />
            <button type="button" onClick={() => setIsNewEncounterOpen(true)} className="btn-primary inline-flex items-center gap-2">
              <Plus className="h-4 w-4" aria-hidden="true" /> Add Patient Encounter
            </button>
            <button type="button" onClick={() => setIsHistoryOpen(true)} className="btn-secondary inline-flex items-center gap-2">
              <History className="h-4 w-4" aria-hidden="true" /> Encounter history
            </button>
          </>
        )}
        counters={[
          { label: "Recent encounters", value: encounters.length },
          { label: "Draft / in progress", value: draftCount, tone: "text-warning" },
          { label: "Submitted", value: completedCount, tone: "text-success" },
          { label: "Admissions linked", value: admittedCount },
        ]}
        beforeList={isNewEncounterOpen && (
          <div className="fixed inset-0 z-[75] flex items-center justify-center bg-slate-950/55 p-3 backdrop-blur-sm sm:p-6" role="dialog" aria-modal="true" aria-labelledby="new-encounter-title">
          <section className="card-medical max-h-[92vh] w-full max-w-3xl overflow-y-auto p-5 shadow-2xl sm:p-6">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div>
                <h2 id="new-encounter-title" className="font-semibold flex items-center gap-2"><Plus className="h-4 w-4" aria-hidden="true" /> New encounter</h2>
                <p className="mt-1 text-xs text-muted-foreground">Create a draft first. Final submission remains a separate, auditable clinical action.</p>
              </div>
              <div className="flex flex-wrap items-center gap-2"><button type="button" onClick={() => setIsNewEncounterOpen(false)} className="btn-ghost" aria-label="Close new encounter form"><X className="h-4 w-4" /></button><div className="flex flex-wrap gap-2 text-[10px]">
                <span className="rounded-full border border-warning/40 bg-warning/5 px-2.5 py-1 font-semibold text-warning">Draft-first</span>
                <span className="rounded-full border border-primary/20 bg-primary/5 px-2.5 py-1 font-medium text-primary">{todayCount} today</span>
              </div></div>
            </div>
            <form onSubmit={createEncounter} className="mt-4 grid gap-3 md:grid-cols-2">
              <div className="md:col-span-2">
                <label htmlFor="encounter-patient-search" className="mb-1 block text-xs font-semibold">Find patient <span className="text-critical">*</span></label>
                <div className="relative">
                  <Search className="absolute left-3 top-3.5 h-4 w-4 text-muted-foreground" />
                  <input id="encounter-patient-search" value={patientSearch} onChange={(e) => setPatientSearch(e.target.value)} className="input-medical w-full pl-9" placeholder="Search by patient name or hospital ID" />
                </div>
                <select id="encounter-patient" value={patientId} onChange={(e) => setPatientId(e.target.value)} className="input-medical mt-2 w-full" required size={Math.min(Math.max(filteredPatients.length, 2), 8)}>
                  <option value="">Select patient…</option>
                  {filteredPatients.map((p) => <option key={p.id} value={p.id}>{p.first_name} {p.last_name} ({p.patient_code})</option>)}
                </select>
                <p className="mt-1 text-[11px] text-muted-foreground">{filteredPatients.length} patient record{filteredPatients.length === 1 ? "" : "s"} available in the authorized directory.</p>
              </div>
              <div>
                <label htmlFor="encounter-symptoms" className="mb-1 block text-xs font-semibold">Presenting symptoms / complaints</label>
                <textarea id="encounter-symptoms" value={symptoms} onChange={(e) => setSymptoms(e.target.value)} className="input-medical w-full" rows={4} placeholder="Document the patient's presenting concerns" />
              </div>
              <div>
                <label htmlFor="encounter-clerking" className="mb-1 block text-xs font-semibold">Clerking / history notes</label>
                <textarea id="encounter-clerking" value={clerking} onChange={(e) => setClerking(e.target.value)} className="input-medical w-full" rows={4} placeholder="Record relevant history and clinical context" />
              </div>
              <div className="md:col-span-2 flex justify-end">
                <button type="submit" className="btn-primary inline-flex items-center gap-2"><FileText className="h-4 w-4" aria-hidden="true" /> Save draft</button>
              </div>
            </form>
          </section></div>
        )}
        listTitle="Recent encounter worklist"
        listDescription="Select a row to open the clinical document. Finalized encounters remain versioned and auditable."
        listMeta={`${visibleEncounters.length} matching record${visibleEncounters.length === 1 ? "" : "s"}`}
        loading={loading}
        empty={encounters.length === 0}
        emptyTitle="No recent encounters"
        emptyDescription="Create a new encounter draft above or adjust the worklist filters."
        bareList
      >
        <WorklistDataTable
          title="Patient Encounter"
          description="Historical and current encounters available to your role. Clinical record access remains governed by server-side permissions."
          rows={visibleEncounters}
          columns={encounterColumns}
          getRowId={(item) => item.id}
          filters={encounterFilters}
          onApplyFilters={applyEncounterFilters}
          onResetFilters={resetEncounterFilters}
          onRefresh={() => { void loadAll(); }}
          refreshing={loading}
          lastUpdated={lastUpdated}
          emptyMessage="No encounters match the selected filters."
          columnPreferenceKey="encounter-worklist"
          rowActions={(item) => <button type="button" className="btn-secondary px-3 py-1.5 text-xs" onClick={() => selectEncounter(item)}>{item.status === "completed" ? "View" : "Edit / View"}</button>}
        />
      </OperationalWorklistShell>
      )}

      {isStandaloneEncounter && !selected && (
        <div role={loading ? "status" : "alert"} className="rounded-xl border border-border bg-card p-5">
          {loading ? "Loading treatment documentation…" : "This encounter is not available in your authorized worklist."}
        </div>
      )}

      {!isStandaloneEncounter && isHistoryOpen && (
        <div className="fixed inset-0 z-[70] bg-background/80 backdrop-blur-sm p-4 sm:p-8" role="dialog" aria-modal="true" aria-labelledby="encounter-history-title">
          <div className="mx-auto flex h-full max-w-5xl flex-col overflow-hidden rounded-3xl border border-border bg-card shadow-2xl">
            <div className="flex items-center justify-between gap-3 border-b border-border p-5">
              <div><h2 id="encounter-history-title" className="text-lg font-semibold">Patient encounter history</h2><p className="text-xs text-muted-foreground">Select an entire row to open the clinical document.</p></div>
              <button type="button" onClick={() => setIsHistoryOpen(false)} className="btn-ghost" aria-label="Close encounter history"><X className="w-5 h-5" /></button>
            </div>
            <div className="flex-1 overflow-auto p-4">
              <div className="overflow-hidden rounded-2xl border border-border">
                {visibleEncounters.map((item) => {
                  const p = patients.find((x) => x.id === item.patient_id);
                  const creator = item.practitioner_id === user?.id ? "You" : "Clinical staff";
                  return <button type="button" key={item.id} onClick={() => selectEncounter(item)} className="grid w-full grid-cols-1 gap-3 border-b border-border p-4 text-left last:border-b-0 hover:bg-muted/40 focus-visible:bg-muted/40 md:grid-cols-[minmax(0,1.6fr)_minmax(110px,0.8fr)_minmax(120px,0.9fr)_90px]">
                    <div className="min-w-0"><p className="font-medium truncate">{p ? `${p.first_name} ${p.last_name}` : "Patient record"}</p><p className="text-xs text-muted-foreground truncate">{p?.patient_code ?? item.patient_id}</p></div>
                    <div><p className="text-xs text-muted-foreground">Date</p><p className="text-sm">{new Date(item.created_at).toLocaleDateString()}</p><p className="text-[10px] text-muted-foreground">{encounterAge(item.created_at)}</p></div>
                    <div><p className="text-xs text-muted-foreground">Created by</p><p className="text-sm">{creator}</p><p className="text-[10px] text-muted-foreground">Version {item.version_no ?? 1}</p></div>
                    <div className="flex items-start justify-start md:justify-end"><span className="rounded-full bg-muted px-2 py-1 text-[10px] capitalize">{item.status}</span></div>
                  </button>;
                })}
                {!encounters.length && <div className="p-10 text-center text-sm text-muted-foreground">No historical encounters are available.</div>}
              </div>
            </div>
          </div>
        </div>
      )}

      {selected && (
        <div className="fixed inset-0 z-[65] bg-slate-950/55 backdrop-blur-sm p-2 sm:p-4" role="dialog" aria-modal="true" aria-labelledby="active-encounter-title">
          <div className="mx-auto flex h-full max-w-6xl flex-col overflow-hidden rounded-2xl border border-border bg-background shadow-2xl">
            <div className="flex flex-wrap items-center justify-between gap-3 border-b border-border bg-card p-4 sm:p-5">
              <div className="min-w-0">
                <p className="text-[10px] font-semibold uppercase tracking-[0.15em] text-primary">{focusTreatment ? "Treatment documentation" : "Active clinical document"}</p>
                <h2 id="active-encounter-title" className="mt-1 text-lg font-semibold truncate">{focusTreatment ? "Treatment Documentation · " : "Encounter · "}{patients.find((p) => p.id === selected.patient_id)?.first_name ?? "Patient"} {patients.find((p) => p.id === selected.patient_id)?.last_name ?? ""}</h2>
                <p className="text-xs text-muted-foreground">{patients.find((p) => p.id === selected.patient_id)?.patient_code ?? selected.patient_id} · {new Date(selected.created_at).toLocaleString()} · {encounterAge(selected.created_at)}</p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <span className={`inline-flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-semibold ${selected.status === "completed" ? "bg-success/10 text-success" : "bg-warning/10 text-warning"}`}><Clock3 className="w-3.5 h-3.5" />{selected.status === "completed" ? `Submitted · v${selected.version_no ?? 1}` : "Draft"}</span>
                {selected.status === "completed" && <button type="button" onClick={beginAmendment} className="btn-secondary inline-flex items-center gap-2"><Pencil className="w-4 h-4" /> Amend</button>}
                <button type="button" onClick={() => void loadHistory(selected.id)} className="btn-secondary inline-flex items-center gap-2"><History className="w-4 h-4" /> Version history</button>
                {selected.status !== "cancelled" && !selected.admission_id && <button type="button" onClick={() => void admitEncounter()} disabled={admitting} className="btn-primary inline-flex items-center gap-2"><BedDouble className="w-4 h-4" />{admitting ? "Admitting…" : "Initiate admission"}</button>}
                {selected.admission_id && <span className="inline-flex items-center gap-2 rounded-lg border border-primary/30 bg-primary/5 px-3 py-2 text-sm font-medium text-primary"><BedDouble className="w-4 h-4" /> Admission active</span>}
                {selected.status !== "completed" && <button type="button" onClick={() => void submitEncounter()} className="btn-primary inline-flex items-center gap-2"><Send className="w-4 h-4" /> Submit for final</button>}
                <button type="button" onClick={closeSelectedEncounter} className="btn-ghost" aria-label="Close active encounter"><X className="w-5 h-5" /></button>
              </div>
            </div>
            {amending && selected.status === "completed" && <section className="mb-5 rounded-2xl border border-warning/40 bg-warning/5 p-5">
              <div className="flex items-start justify-between gap-3"><div><h3 className="font-semibold flex items-center gap-2"><Pencil className="w-4 h-4" /> Amend finalized encounter</h3><p className="mt-1 text-xs text-muted-foreground">Amendments create a new document version. The previous finalized snapshot remains preserved.</p></div><span className="rounded-full border border-warning/40 px-2 py-1 text-[10px] font-semibold">Version {selected.version_no ?? 1} → {(selected.version_no ?? 1) + 1}</span></div>
              <div className="mt-4 grid gap-3 md:grid-cols-2"><textarea value={amendmentSymptoms} onChange={(e) => setAmendmentSymptoms(e.target.value)} className="input-medical" rows={4} placeholder="Symptoms / presentation" /><textarea value={amendmentClerking} onChange={(e) => setAmendmentClerking(e.target.value)} className="input-medical" rows={4} placeholder="Clerking / history" /><input value={amendmentPrincipal} onChange={(e) => setAmendmentPrincipal(e.target.value)} className="input-medical" placeholder="Principal diagnosis" /><textarea value={amendmentPlan} onChange={(e) => setAmendmentPlan(e.target.value)} className="input-medical" rows={3} placeholder="Treatment plan" /></div>
              <div className="mt-3"><label className="text-xs font-semibold">Amendment reason</label><textarea value={amendmentReason} onChange={(e) => setAmendmentReason(e.target.value)} className="input-medical mt-1 w-full" rows={2} placeholder="Why is this finalized clinical document being amended?" required /></div>
              <div className="mt-4 flex flex-wrap justify-end gap-2"><button type="button" onClick={() => setAmending(false)} className="btn-ghost">Cancel</button><button type="button" onClick={() => void saveAmendment()} disabled={amendmentBusy || !amendmentReason.trim()} className="btn-primary inline-flex items-center gap-2"><Save className="w-4 h-4" />{amendmentBusy ? "Saving…" : "Save amendment"}</button></div>
            </section>}
            <div className="flex-1 overflow-auto p-2 sm:p-4">
              <div className="grid gap-4 lg:grid-cols-[minmax(220px,260px)_minmax(0,1fr)]">
                <ClinicalSafetyContext patientId={activePatientId} encounterId={selected.id} />
                <div className="min-w-0 space-y-4 pb-20">
                  <section ref={treatmentDocumentationRef} id="treatment-documentation" className="rounded-2xl border border-border bg-card p-4 sm:p-5">
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div>
                        <h3 tabIndex={-1} className="font-semibold flex items-center gap-2"><FileText className="w-4 h-4 text-primary" /> Clerking sheet</h3>
                        <p className="mt-1 text-xs text-muted-foreground">Keep the clinical narrative central. Orders and treatment actions are opened only when needed.</p>
                      </div>
                      {selected.status !== "completed" && (
                        <div className="flex flex-wrap gap-2">
                          <button
                            type="button"
                            className="btn-secondary text-xs"
                            onClick={() => {
                              const principal = diagnoses.find((dx) => dx.is_principal)?.diagnosis;
                              if (principal && !draftTreatmentPlan.trim()) setDraftTreatmentPlan(`Assessment: ${principal}\n\n`);
                              toast({ title: principal ? "Clinical context prepared" : "Clerking sheet ready", description: principal ? "The principal diagnosis has been placed in the treatment-plan draft for clinician review." : "Enter the narrative findings and save the draft." });
                            }}
                          >Prepare assessment</button>
                          <button type="button" className="btn-ghost text-xs" onClick={() => {
                            const v = latestVitals?.[0];
                            if (!v) return toast({ title: "No recent vitals available", description: "Record triage/vitals first, then return to the encounter." });
                            const block = `Latest vitals — BP ${v.systolic ?? "—"}/${v.diastolic ?? "—"} · Pulse ${v.pulse_rate ?? "—"} · Temp ${v.temperature ?? "—"} · SpO₂ ${v.oxygen_saturation ?? "—"}%\n`;
                            if (!draftClerking.includes("Latest vitals —")) setDraftClerking((current) => current ? `${current.trim()}\n\n${block}` : block);
                            toast({ title: "Latest vitals prepared", description: "Review the inserted values and save the clerking draft." });
                          }}>Auto-fill latest vitals</button>
                        </div>
                      )}
                    </div>
                    {selected.status !== "completed" ? (
                      <div className="mt-4 space-y-3">
                        <div className="grid gap-3 md:grid-cols-2">
                          <div><label className="mb-1 block text-xs font-semibold" htmlFor="draft-symptoms">Symptoms / presentation</label><textarea id="draft-symptoms" value={draftSymptoms} onChange={(e) => setDraftSymptoms(e.target.value)} className="input-medical w-full" rows={5} placeholder="Document the presenting concerns" /></div>
                          <div><label className="mb-1 block text-xs font-semibold" htmlFor="draft-clerking">Clerking / history</label><textarea id="draft-clerking" value={draftClerking} onChange={(e) => setDraftClerking(e.target.value)} className="input-medical w-full" rows={5} placeholder="Record relevant history, examination and clinical findings" /></div>
                          <div className="md:col-span-2"><label className="mb-1 block text-xs font-semibold" htmlFor="draft-treatment-plan">Assessment / treatment plan</label><textarea ref={treatmentPlanInputRef} id="draft-treatment-plan" value={draftTreatmentPlan} onChange={(e) => setDraftTreatmentPlan(e.target.value)} className="input-medical w-full" rows={4} placeholder="Document assessment, treatment plan and follow-up" /></div>
                        </div>
                        <div className="flex flex-wrap items-center justify-between gap-3">
                          <p aria-live="polite" className={`text-xs ${draftSaveState === "error" ? "text-critical" : "text-muted-foreground"}`}>
                            {draftSaveState === "saving" ? "Saving changes…" : draftSaveState === "pending" ? "Changes will save automatically…" : draftSaveState === "error" ? "Autosave failed. Retry or keep this encounter open." : "All changes saved"}
                          </p>
                          <button type="button" onClick={() => void saveDraft(true)} disabled={draftSaving} className="btn-secondary inline-flex items-center gap-2"><Save className="h-4 w-4" />{draftSaving ? "Saving draft…" : "Save now"}</button>
                        </div>
                      </div>
                    ) : (
                      <div className="mt-4 grid gap-4 md:grid-cols-2">
                        <div><h4 className="text-xs font-semibold uppercase tracking-wide text-muted-foreground">Symptoms / presentation</h4><p className="mt-2 text-sm whitespace-pre-wrap">{selected.symptoms || "—"}</p></div>
                        <div><h4 className="text-xs font-semibold uppercase tracking-wide text-muted-foreground">Clerking / history</h4><p className="mt-2 text-sm whitespace-pre-wrap">{selected.clerking_notes || "—"}</p></div>
                        <div className="md:col-span-2"><h4 ref={treatmentPlanHeadingRef} tabIndex={-1} className="text-xs font-semibold uppercase tracking-wide text-muted-foreground">Assessment / treatment plan</h4><p className="mt-2 text-sm whitespace-pre-wrap">{selected.treatment_plan || "Not yet documented"}</p></div>
                      </div>
                    )}
                  </section>

                  <section className="rounded-2xl border border-border bg-card p-4 sm:p-5">
                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <div><h3 className="font-semibold">Clinical quick actions</h3><p className="text-xs text-muted-foreground mt-1">Open one focused action at a time. Server-side workflow authorization remains enforced.</p></div>
                      <span className="text-[11px] text-muted-foreground">{diagnoses.length + labOrders.length + imagingOrders.length + serviceOrders.length + prescriptions.length} documented action{diagnoses.length + labOrders.length + imagingOrders.length + serviceOrders.length + prescriptions.length === 1 ? "" : "s"}</span>
                    </div>
                    {selected.status !== "completed" && canUseQuickActions ? (
                      <div className="mt-4 grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-5">
                        <button type="button" onClick={() => { setQuickAction("diagnosis"); setQuickSearch(""); }} className="btn-secondary min-h-16 flex-col gap-1 text-xs"><Plus className="h-4 w-4" />Add diagnosis<span className="text-[10px] text-muted-foreground">{diagnoses.length} documented</span></button>
                        <button type="button" onClick={() => { setQuickAction("lab"); setQuickSearch(""); }} className="btn-secondary min-h-16 flex-col gap-1 text-xs"><FlaskConical className="h-4 w-4" />Order lab<span className="text-[10px] text-muted-foreground">{labOrders.length} ordered</span></button>
                        <button type="button" onClick={() => { setQuickAction("imaging"); setQuickSearch(""); }} className="btn-secondary min-h-16 flex-col gap-1 text-xs"><ScanLine className="h-4 w-4" />Order radiology<span className="text-[10px] text-muted-foreground">{imagingOrders.length} ordered</span></button>
                        <button type="button" onClick={() => { setQuickAction("medication"); setQuickSearch(""); const principal = diagnoses.find((dx) => dx.is_principal); setSelectedDiagnosisId(principal?.id ?? ""); }} className="btn-secondary min-h-16 flex-col gap-1 text-xs"><Pill className="h-4 w-4" />Prescribe<span className="text-[10px] text-muted-foreground">{prescriptions.length} prescribed</span></button>
                        <button type="button" onClick={() => { setQuickAction("service"); setQuickSearch(""); }} className="btn-secondary min-h-16 flex-col gap-1 text-xs"><ClipboardList className="h-4 w-4" />Other service<span className="text-[10px] text-muted-foreground">{serviceOrders.length} ordered</span></button>
                      </div>
                    ) : (
                      <div className="mt-4 rounded-xl border border-border bg-muted/20 p-3 text-xs text-muted-foreground">{selected.status === "completed" ? "Finalized encounter: clinical actions are read-only." : "Quick clinical actions are available to clinician roles for draft encounters."}</div>
                    )}
                    {principalRequiredError && <p role="alert" className="mt-3 rounded-lg border border-critical/40 bg-critical/5 p-3 text-sm text-critical">A Principal Diagnosis is required before final submission.</p>}
                    <div className="mt-4 flex flex-wrap gap-2">
                      <button type="button" onClick={() => { setQuickAction("diagnosis"); setQuickSearch(""); }} className="rounded-full border border-primary/20 bg-primary/5 px-3 py-1.5 text-xs font-medium">Diagnoses · {diagnoses.length}</button>
                      <button type="button" onClick={() => { setQuickAction("lab"); setQuickSearch(""); }} className="rounded-full border border-border px-3 py-1.5 text-xs">Labs · {labOrders.length}</button>
                      <button type="button" onClick={() => { setQuickAction("imaging"); setQuickSearch(""); }} className="rounded-full border border-border px-3 py-1.5 text-xs">Radiology · {imagingOrders.length}</button>
                      <button type="button" onClick={() => { setQuickAction("medication"); setQuickSearch(""); }} className="rounded-full border border-border px-3 py-1.5 text-xs">Meds · {prescriptions.length}</button>
                      <button type="button" onClick={() => { setQuickAction("service"); setQuickSearch(""); }} className="rounded-full border border-border px-3 py-1.5 text-xs">Services · {serviceOrders.length}</button>
                    </div>
                  </section>

                  <section className="rounded-2xl border border-border bg-card p-4 sm:p-5">
                    <div className="flex items-center justify-between gap-3">
                      <div><h3 className="font-semibold">Documented clinical actions</h3><p className="text-xs text-muted-foreground mt-1">Compact summaries keep downstream work visible without recreating the full order forms.</p></div>
                    </div>
                    <div className="mt-3 grid gap-2 sm:grid-cols-2">
                      {[...diagnoses.map((dx) => ({ key: `dx-${dx.id}`, label: dx.diagnosis, meta: dx.is_principal ? "Principal diagnosis" : "Provisional diagnosis" })),
                        ...labOrders.slice(0, 5).map((o) => ({ key: `lab-${o.id}`, label: o.test_name || "Laboratory test", meta: `Lab · ${o.status || "ordered"}` })),
                        ...imagingOrders.slice(0, 5).map((o) => ({ key: `img-${o.id}`, label: o.study_name || o.modality || "Imaging study", meta: `Radiology · ${o.status || "ordered"}` })),
                        ...prescriptions.slice(0, 5).map((o) => ({ key: `rx-${o.id}`, label: o.medication, meta: `Medication · ${o.frequency || "frequency not recorded"}` })),
                        ...serviceOrders.slice(0, 5).map((o) => ({ key: `svc-${o.id}`, label: o.service_name || "Other service", meta: `Service · ${o.status || "ordered"}` }))].slice(0, 12).map((item) => (
                          <div key={item.key} className="flex items-center justify-between gap-3 rounded-xl border border-border px-3 py-2.5"><div className="min-w-0"><p className="truncate text-sm font-medium">{item.label}</p><p className="text-[11px] text-muted-foreground">{item.meta}</p></div></div>
                        ))}
                    </div>
                    {!diagnoses.length && !labOrders.length && !imagingOrders.length && !prescriptions.length && !serviceOrders.length && <p className="text-sm text-muted-foreground">No clinical actions documented yet.</p>}
                  </section>
                </div>
              </div>
            </div>

            {selected.status !== "completed" && canUseQuickActions && (
              <div className="sticky bottom-0 z-10 border-t border-border bg-card/95 px-3 py-2.5 backdrop-blur sm:px-4">
                <div className="mx-auto flex max-w-5xl flex-wrap items-center justify-center gap-2">
                  <button type="button" onClick={() => { setQuickAction("diagnosis"); setQuickSearch(""); }} className="btn-secondary text-xs"><Plus className="mr-1.5 inline h-3.5 w-3.5" />Diagnosis</button>
                  <button type="button" onClick={() => { setQuickAction("lab"); setQuickSearch(""); }} className="btn-secondary text-xs"><FlaskConical className="mr-1.5 inline h-3.5 w-3.5" />Lab</button>
                  <button type="button" onClick={() => { setQuickAction("imaging"); setQuickSearch(""); }} className="btn-secondary text-xs"><ScanLine className="mr-1.5 inline h-3.5 w-3.5" />Radiology</button>
                  <button type="button" onClick={() => { setQuickAction("medication"); setQuickSearch(""); const principal = diagnoses.find((dx) => dx.is_principal); setSelectedDiagnosisId(principal?.id ?? ""); }} className="btn-primary text-xs"><Pill className="mr-1.5 inline h-3.5 w-3.5" />Prescribe</button>
                  <button type="button" onClick={() => { setQuickAction("service"); setQuickSearch(""); }} className="btn-secondary text-xs"><ClipboardList className="mr-1.5 inline h-3.5 w-3.5" />Other service</button>
                </div>
              </div>
            )}
      {quickAction && selected && (
        <QuickActionModal
          action={quickAction}
          selected={selected}
          diagnoses={diagnoses}
          quickSearch={quickSearch}
          setQuickSearch={setQuickSearch}
          quickNotes={quickNotes}
          setQuickNotes={setQuickNotes}
          quickPriority={quickPriority}
          setQuickPriority={setQuickPriority}
          selectedLabCode={selectedLabCode}
          setSelectedLabCode={setSelectedLabCode}
          selectedImaging={selectedImaging}
          setSelectedImaging={setSelectedImaging}
          selectedServiceCode={selectedServiceCode}
          setSelectedServiceCode={setSelectedServiceCode}
          selectedMedication={selectedMedication}
          setSelectedMedication={setSelectedMedication}
          labCatalogue={labCatalogue}
          labPanels={labPanels}
          selectedLabPanelId={selectedLabPanelId}
          setSelectedLabPanelId={setSelectedLabPanelId}
          imagingCatalogue={imagingCatalogue}
          serviceCatalogue={serviceCatalogue}
          medicationCatalogue={medicationCatalogue}
          catalogLoading={catalogLoading}
          onClose={() => setQuickAction(null)}
          addDiagnosis={addDiagnosis}
          setPrincipal={setPrincipal}
          newDx={newDx}
          setNewDx={setNewDx}
          addPrescription={addPrescription}
          med={med}
          setMed={setMed}
          dose={dose}
          setDose={setDose}
          freq={freq}
          setFreq={setFreq}
          duration={duration}
          setDuration={setDuration}
          selectedDiagnosisId={selectedDiagnosisId}
          setSelectedDiagnosisId={setSelectedDiagnosisId}
          createLabOrder={async () => {
            if (!selectedLabCode && !selectedLabPanelId) return toast({ title: "Select a laboratory test or panel", variant: "destructive" });
            const { error } = selectedLabPanelId
              ? await db.rpc("create_encounter_lab_panel_order", { _encounter_id: selected.id, _group_id: selectedLabPanelId, _priority: quickPriority, _clinical_notes: quickNotes || null } as never)
              : await db.rpc("create_encounter_lab_order", { _encounter_id: selected.id, _test_code: selectedLabCode, _priority: quickPriority, _clinical_notes: quickNotes || null });
            if (error) return toast({ title: "Laboratory order failed", description: error.message, variant: "destructive" });
            toast({ title: selectedLabPanelId ? "Laboratory panel ordered" : "Laboratory order added", description: "The order is linked to this encounter and follows the Accounts payment gate." });
            setQuickAction(null); setQuickNotes(""); setSelectedLabCode(""); setSelectedLabPanelId(""); void loadDetails(selected.id);
          }}
          createImagingOrder={async () => {
            if (!selectedImaging.study.trim()) return toast({ title: "Select an imaging study", variant: "destructive" });
            const { error } = await db.rpc("create_encounter_imaging_order", { _encounter_id: selected.id, _modality: selectedImaging.modality, _study_name: selectedImaging.study.trim(), _body_site: selectedImaging.bodySite || null, _priority: quickPriority, _clinical_indication: quickNotes || null });
            if (error) return toast({ title: "Radiology order failed", description: error.message, variant: "destructive" });
            toast({ title: "Radiology order added", description: "The imaging request is now linked to this encounter." });
            setQuickAction(null); setQuickNotes(""); setSelectedImaging({ modality: "X-Ray", study: "", bodySite: "" }); void loadDetails(selected.id);
          }}
          createServiceOrder={async () => {
            if (!selectedServiceCode) return toast({ title: "Select a service", variant: "destructive" });
            const { error } = await db.rpc("create_encounter_service_order", { _encounter_id: selected.id, _service_code: selectedServiceCode, _notes: quickNotes || null });
            if (error) return toast({ title: "Service order failed", description: error.message, variant: "destructive" });
            toast({ title: "Service order added", description: "The service request is now linked to this encounter." });
            setQuickAction(null); setQuickNotes(""); setSelectedServiceCode(""); void loadDetails(selected.id);
          }}
        />
      )}
          </div>
        </div>
      )}
      {showVersionHistory && selected && (
        <div className="fixed inset-0 z-[80] bg-slate-950/60 backdrop-blur-sm p-3 sm:p-6" role="dialog" aria-modal="true" aria-labelledby="encounter-version-history-title">
          <div className="mx-auto flex h-full max-w-6xl flex-col overflow-hidden rounded-3xl border border-border bg-background shadow-2xl">
            <div className="flex items-center justify-between gap-3 border-b border-border bg-card p-5">
              <div><p className="text-[10px] font-semibold uppercase tracking-[0.15em] text-primary">Audit & document history</p><h2 id="encounter-version-history-title" className="text-lg font-semibold">Encounter version history</h2><p className="text-xs text-muted-foreground">Finalized versions remain immutable snapshots; amendments create a new version.</p></div>
              <button type="button" onClick={() => setShowVersionHistory(false)} className="btn-ghost" aria-label="Close version history"><X className="w-5 h-5" /></button>
            </div>
            <div className="flex-1 overflow-auto p-5 space-y-6">
              {historyLoading ? <div className="p-8 text-center text-sm text-muted-foreground">Loading audit history…</div> : <>
                <section><h3 className="mb-3 flex items-center gap-2 font-semibold"><History className="h-4 w-4 text-primary" /> Document versions</h3><div className="space-y-3">{versionHistory.map((v) => <article key={v.id} className="rounded-2xl border border-border bg-card p-4"><div className="flex flex-wrap items-center justify-between gap-2"><div><span className="font-semibold">Version {v.version_no}</span><span className="ml-2 rounded-full bg-muted px-2 py-1 text-[10px] uppercase">{v.action}</span></div><span className="text-xs text-muted-foreground">{new Date(v.changed_at).toLocaleString()}</span></div><p className="mt-2 text-xs text-muted-foreground">Changed by: {v.changed_by === user?.id ? "You" : v.changed_by || "Recorded clinical actor"}</p></article>)}{!versionHistory.length && <p className="text-sm text-muted-foreground">No version snapshots are available yet.</p>}</div></section>
                <section><h3 className="mb-3 flex items-center gap-2 font-semibold"><ShieldAlert className="h-4 w-4 text-critical" /> Audit events</h3><p className="mb-3 text-xs text-muted-foreground">{user?.roles?.includes("admin") ? "Administrative audit events for this encounter." : "Administrative audit events are restricted to authorized administrators."}</p><div className="space-y-2">{auditHistory.map((a) => <article key={a.id} className="rounded-xl border border-border p-3"><div className="flex flex-wrap justify-between gap-2"><div><span className="font-medium text-sm">{a.action}</span><span className="ml-2 text-[10px] uppercase text-muted-foreground">{a.severity || "info"}</span></div><span className="text-xs text-muted-foreground">{new Date(a.created_at).toLocaleString()}</span></div><p className="mt-1 text-xs text-muted-foreground">Actor: {a.actor_id === user?.id ? "You" : a.actor_id || "System"}</p></article>)}{!auditHistory.length && <p className="text-sm text-muted-foreground">No audit events are available for this encounter.</p>}</div></section>
              </>}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
