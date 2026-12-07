export function calculateBmi(weightKg: number, heightCm: number): number | null {
  if (!Number.isFinite(weightKg) || !Number.isFinite(heightCm) || weightKg <= 0 || heightCm <= 0) {
    return null;
  }

  const heightM = heightCm / 100;
  return Number((weightKg / (heightM * heightM)).toFixed(1));
}

export function classifyBmi(bmi: number | null): string {
  if (bmi === null) return 'unknown';
  if (bmi < 18.5) return 'underweight';
  if (bmi < 25) return 'normal';
  if (bmi < 30) return 'overweight';
  return 'obesity';
}

export interface VitalPriorityInput {
  systolic?: number | null;
  diastolic?: number | null;
  pulseRate?: number | null;
  temperature?: number | null;
  oxygenSaturation?: number | null;
}

export type VitalPriority = 'critical' | 'urgent' | 'moderate' | 'routine';

export function classifyVitalPriority(vitals: VitalPriorityInput): VitalPriority {
  const { systolic, diastolic, pulseRate, temperature, oxygenSaturation } = vitals;

  if (
    (oxygenSaturation != null && oxygenSaturation < 90) ||
    (systolic != null && systolic >= 180) ||
    (diastolic != null && diastolic >= 120) ||
    (systolic != null && systolic < 80) ||
    (pulseRate != null && (pulseRate < 40 || pulseRate > 150)) ||
    (temperature != null && (temperature >= 40 || temperature < 34))
  ) {
    return 'critical';
  }

  if (
    (oxygenSaturation != null && oxygenSaturation < 94) ||
    (systolic != null && (systolic >= 160 || systolic < 90)) ||
    (diastolic != null && diastolic >= 100) ||
    (pulseRate != null && (pulseRate < 50 || pulseRate > 120)) ||
    (temperature != null && (temperature >= 38.5 || temperature < 35))
  ) {
    return 'urgent';
  }

  if (
    (systolic != null && systolic >= 140) ||
    (diastolic != null && diastolic >= 90) ||
    (pulseRate != null && (pulseRate < 60 || pulseRate > 100)) ||
    (temperature != null && temperature >= 37.5)
  ) {
    return 'moderate';
  }

  return 'routine';
}


export type ClinicalWorkflowDomain =
  | 'encounter'
  | 'treatment'
  | 'review'
  | 'medication'
  | 'documentation'
  | 'disposition'
  | 'follow_up'
  | 'specialty';

export type ClinicalWorkflowStepStatus =
  | 'pending'
  | 'in_progress'
  | 'completed'
  | 'not_applicable'
  | 'blocked';

export interface ClinicalWorkflowStep {
  id: string;
  domain: ClinicalWorkflowDomain;
  status: ClinicalWorkflowStepStatus;
  required: boolean;
  dependsOn?: string[];
}

export type ClinicalRecordStatus = 'open' | 'signed' | 'closed';

export interface ClinicalWorkflowReadiness {
  canSign: boolean;
  canClose: boolean;
  readOnly: boolean;
  incompleteStepIds: string[];
  blockedSteps: Array<{ stepId: string; dependencyIds: string[] }>;
  nextStepId: string | null;
}

const CLINICAL_WORKFLOW_DOMAINS = new Set<ClinicalWorkflowDomain>([
  'encounter', 'treatment', 'review', 'medication',
  'documentation', 'disposition', 'follow_up', 'specialty',
]);

const CLINICAL_WORKFLOW_STEP_STATUSES = new Set<ClinicalWorkflowStepStatus>([
  'pending', 'in_progress', 'completed', 'not_applicable', 'blocked',
]);

function isCompleteWorkflowStep(step: ClinicalWorkflowStep): boolean {
  return step.status === 'completed' || (step.status === 'not_applicable' && !step.required);
}

/**
 * Evaluates configured workflow readiness only. It never signs, closes, diagnoses,
 * prescribes, administers medication, or mutates a clinical record.
 *
 * Required steps and every transitive prerequisite of those steps form the
 * blocking set. An unrelated optional step may remain incomplete without
 * preventing sign-off.
 */
export function evaluateClinicalWorkflowReadiness(
  steps: readonly ClinicalWorkflowStep[],
  recordStatus: ClinicalRecordStatus,
): ClinicalWorkflowReadiness {
  if (!['open', 'signed', 'closed'].includes(recordStatus)) {
    throw new Error(`Unsupported clinical record status: ${recordStatus}`);
  }
  if (!Array.isArray(steps) || steps.length === 0 || !steps.some(step => step.required)) {
    throw new Error('Clinical workflow readiness requires at least one configured required step.');
  }

  const stepsById = new Map<string, ClinicalWorkflowStep>();
  for (const step of steps) {
    if (!step || typeof step.id !== 'string' || !step.id.trim() || step.id !== step.id.trim()) {
      throw new Error('Clinical workflow step ids must be non-empty and trimmed.');
    }
    if (!CLINICAL_WORKFLOW_DOMAINS.has(step.domain)) {
      throw new Error(`Unsupported clinical workflow domain for step "${step.id}".`);
    }
    if (!CLINICAL_WORKFLOW_STEP_STATUSES.has(step.status)) {
      throw new Error(`Unsupported clinical workflow status for step "${step.id}".`);
    }
    if (typeof step.required !== 'boolean') {
      throw new Error(`Clinical workflow step "${step.id}" must declare whether it is required.`);
    }
    if (step.dependsOn !== undefined && (
      !Array.isArray(step.dependsOn)
      || step.dependsOn.some(id => typeof id !== 'string' || !id.trim() || id !== id.trim())
    )) {
      throw new Error(`Clinical workflow dependencies for "${step.id}" must be trimmed step-id strings.`);
    }
    if (new Set(step.dependsOn ?? []).size !== (step.dependsOn ?? []).length) {
      throw new Error(`Clinical workflow step "${step.id}" contains duplicate dependencies.`);
    }
    if (stepsById.has(step.id)) throw new Error(`Duplicate clinical workflow step id: ${step.id}`);
    stepsById.set(step.id, step);
  }

  for (const step of steps) {
    for (const dependencyId of step.dependsOn ?? []) {
      if (!stepsById.has(dependencyId)) {
        throw new Error(`Clinical workflow step "${step.id}" depends on unknown step "${dependencyId}".`);
      }
    }
  }

  const visiting = new Set<string>();
  const visited = new Set<string>();
  const assertAcyclic = (stepId: string): void => {
    if (visiting.has(stepId)) throw new Error(`Clinical workflow dependency cycle includes "${stepId}".`);
    if (visited.has(stepId)) return;
    visiting.add(stepId);
    for (const dependencyId of stepsById.get(stepId)?.dependsOn ?? []) assertAcyclic(dependencyId);
    visiting.delete(stepId);
    visited.add(stepId);
  };
  for (const stepId of stepsById.keys()) assertAcyclic(stepId);

  const blockingIds = new Set<string>();
  const includePrerequisites = (stepId: string): void => {
    if (blockingIds.has(stepId)) return;
    blockingIds.add(stepId);
    for (const dependencyId of stepsById.get(stepId)?.dependsOn ?? []) includePrerequisites(dependencyId);
  };
  for (const step of steps) if (step.required) includePrerequisites(step.id);

  const incompleteStepIds = steps
    .filter(step => blockingIds.has(step.id) && !isCompleteWorkflowStep(step))
    .map(step => step.id);

  const blockedSteps = steps
    .filter(step => blockingIds.has(step.id))
    .flatMap(step => {
      const dependencyIds = (step.dependsOn ?? []).filter(dependencyId => {
        const dependency = stepsById.get(dependencyId);
        return dependency !== undefined && !isCompleteWorkflowStep(dependency);
      });
      return dependencyIds.length > 0 ? [{ stepId: step.id, dependencyIds }] : [];
    });

  const canProceed = incompleteStepIds.length === 0 && blockedSteps.length === 0;
  const nextStep = steps.find(step =>
    blockingIds.has(step.id)
    && !isCompleteWorkflowStep(step)
    && (step.dependsOn ?? []).every(dependencyId => {
      const dependency = stepsById.get(dependencyId);
      return dependency !== undefined && isCompleteWorkflowStep(dependency);
    }),
  );

  return {
    canSign: recordStatus === 'open' && canProceed,
    canClose: recordStatus === 'signed' && canProceed,
    readOnly: recordStatus !== 'open',
    incompleteStepIds,
    blockedSteps,
    nextStepId: nextStep?.id ?? null,
  };
}
