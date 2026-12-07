import assert from 'node:assert/strict';
import { evaluateClinicalWorkflowReadiness } from '../src/lib/himsWorkflow.ts';

const baseSteps = [
  { id: 'identity', domain: 'encounter', status: 'completed', required: true },
  { id: 'assessment', domain: 'encounter', status: 'completed', required: true, dependsOn: ['identity'] },
  { id: 'results-review', domain: 'review', status: 'pending', required: true, dependsOn: ['assessment'] },
  { id: 'treatment-plan', domain: 'treatment', status: 'completed', required: true, dependsOn: ['assessment'] },
  { id: 'documentation', domain: 'documentation', status: 'completed', required: true, dependsOn: ['treatment-plan'] },
  { id: 'disposition', domain: 'disposition', status: 'completed', required: true, dependsOn: ['results-review'] },
  { id: 'follow-up', domain: 'follow_up', status: 'completed', required: true, dependsOn: ['disposition'] },
  { id: 'optional-audit-note', domain: 'documentation', status: 'pending', required: false },
];

const pendingReview = evaluateClinicalWorkflowReadiness(baseSteps, 'open');
assert.equal(pendingReview.canSign, false);
assert.equal(pendingReview.canClose, false);
assert.equal(pendingReview.readOnly, false);
assert.equal(pendingReview.nextStepId, 'results-review');
assert.deepEqual(pendingReview.incompleteStepIds, ['results-review']);
assert.deepEqual(pendingReview.blockedSteps, [{ stepId: 'disposition', dependencyIds: ['results-review'] }]);

const completedSteps = baseSteps.map(step =>
  step.id === 'results-review' ? { ...step, status: 'completed' } : step,
);
const readyToSign = evaluateClinicalWorkflowReadiness(completedSteps, 'open');
assert.equal(readyToSign.canSign, true);
assert.equal(readyToSign.canClose, false);
assert.equal(readyToSign.nextStepId, null);
assert.deepEqual(readyToSign.incompleteStepIds, []);

const signed = evaluateClinicalWorkflowReadiness(completedSteps, 'signed');
assert.equal(signed.canSign, false);
assert.equal(signed.canClose, true);
assert.equal(signed.readOnly, true);

const closed = evaluateClinicalWorkflowReadiness(completedSteps, 'closed');
assert.equal(closed.canSign, false);
assert.equal(closed.canClose, false);
assert.equal(closed.readOnly, true);

// An unrelated optional item must not block signing.
const optionalOnlyIncomplete = evaluateClinicalWorkflowReadiness([
  { id: 'assessment', domain: 'encounter', status: 'completed', required: true },
  { id: 'optional', domain: 'documentation', status: 'pending', required: false },
], 'open');
assert.equal(optionalOnlyIncomplete.canSign, true);
assert.deepEqual(optionalOnlyIncomplete.incompleteStepIds, []);

// A prerequisite remains blocking even if its own required flag is false.
const optionalPrerequisite = evaluateClinicalWorkflowReadiness([
  { id: 'final-review', domain: 'review', status: 'pending', required: true, dependsOn: ['optional-prep'] },
  { id: 'optional-prep', domain: 'encounter', status: 'pending', required: false },
], 'open');
assert.equal(optionalPrerequisite.canSign, false);
assert.equal(optionalPrerequisite.nextStepId, 'optional-prep');
assert.deepEqual(optionalPrerequisite.incompleteStepIds, ['final-review', 'optional-prep']);

// A required step cannot be waived as not applicable.
const requiredNotApplicable = evaluateClinicalWorkflowReadiness([
  { id: 'assessment', domain: 'encounter', status: 'not_applicable', required: true },
], 'open');
assert.deepEqual(requiredNotApplicable.incompleteStepIds, ['assessment']);
assert.equal(requiredNotApplicable.canSign, false);

// A non-required not-applicable prerequisite is complete.
const notApplicablePrerequisite = evaluateClinicalWorkflowReadiness([
  { id: 'final-review', domain: 'review', status: 'completed', required: true, dependsOn: ['optional-prep'] },
  { id: 'optional-prep', domain: 'encounter', status: 'not_applicable', required: false },
], 'open');
assert.equal(notApplicablePrerequisite.canSign, true);

assert.throws(() => evaluateClinicalWorkflowReadiness([], 'open'), /at least one configured required step/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'optional-only', domain: 'encounter', status: 'pending', required: false },
], 'open'), /at least one configured required step/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'missing', domain: 'review', status: 'pending', required: true, dependsOn: ['unknown'] },
], 'open'), /depends on unknown step/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'first', domain: 'encounter', status: 'pending', required: true, dependsOn: ['second'] },
  { id: 'second', domain: 'review', status: 'pending', required: true, dependsOn: ['first'] },
], 'open'), /dependency cycle/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'duplicate', domain: 'encounter', status: 'pending', required: true },
  { id: 'duplicate', domain: 'review', status: 'pending', required: true },
], 'open'), /Duplicate clinical workflow step id/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'same-dependency', domain: 'encounter', status: 'pending', required: true },
  { id: 'consumer', domain: 'review', status: 'pending', required: true, dependsOn: ['same-dependency', 'same-dependency'] },
], 'open'), /duplicate dependencies/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: ' padded ', domain: 'encounter', status: 'pending', required: true },
], 'open'), /non-empty and trimmed/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'bad-domain', domain: 'unknown', status: 'pending', required: true },
], 'open'), /Unsupported clinical workflow domain/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'bad-status', domain: 'encounter', status: 'unknown', required: true },
], 'open'), /Unsupported clinical workflow status/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'bad-dependency', domain: 'encounter', status: 'pending', required: true, dependsOn: [' padded '] },
], 'open'), /trimmed step-id strings/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'bad-required', domain: 'encounter', status: 'pending', required: 'yes' },
], 'open'), /must declare whether it is required/);
assert.throws(() => evaluateClinicalWorkflowReadiness([
  { id: 'valid', domain: 'encounter', status: 'pending', required: true },
], 'archived'), /Unsupported clinical record status/);

console.log('Clinical workflow readiness contract passed.');
