import assert from 'node:assert/strict';
import { evaluateClinicalWorkflowReadiness } from '../src/lib/himsWorkflow.ts';

const steps = [
  { id: 'identity', domain: 'encounter', status: 'completed', required: true },
  { id: 'assessment', domain: 'encounter', status: 'completed', required: true, dependsOn: ['identity'] },
  { id: 'results-review', domain: 'review', status: 'pending', required: true, dependsOn: ['assessment'] },
  { id: 'medication-reconciliation', domain: 'medication', status: 'completed', required: true, dependsOn: ['assessment'] },
  { id: 'treatment-plan', domain: 'treatment', status: 'completed', required: true, dependsOn: ['assessment'] },
  { id: 'administration', domain: 'medication', status: 'not_applicable', required: false, dependsOn: ['medication-reconciliation'] },
  { id: 'documentation', domain: 'documentation', status: 'completed', required: true, dependsOn: ['treatment-plan'] },
  { id: 'disposition', domain: 'disposition', status: 'completed', required: true, dependsOn: ['results-review'] },
  { id: 'follow-up', domain: 'follow_up', status: 'completed', required: true, dependsOn: ['disposition'] },
  { id: 'specialty-review', domain: 'specialty', status: 'completed', required: true, dependsOn: ['assessment'] },
];

const pendingReview = evaluateClinicalWorkflowReadiness(steps, 'open');
assert.equal(pendingReview.canSign, false);
assert.equal(pendingReview.nextStepId, 'results-review');
assert.deepEqual(pendingReview.blockedSteps, [{ stepId: 'disposition', dependencyIds: ['results-review'] }]);

const completedSteps = steps.map(step =>
  step.id === 'results-review' ? { ...step, status: 'completed' } : step,
);
const readyToSign = evaluateClinicalWorkflowReadiness(completedSteps, 'open');
assert.equal(readyToSign.canSign, true);
assert.equal(readyToSign.canClose, false);
assert.equal(readyToSign.readOnly, false);
assert.equal(readyToSign.nextStepId, null);

const signed = evaluateClinicalWorkflowReadiness(completedSteps, 'signed');
assert.equal(signed.canSign, false);
assert.equal(signed.canClose, true);
assert.equal(signed.readOnly, true);

const requiredNotApplicable = evaluateClinicalWorkflowReadiness([
  { id: 'assessment', domain: 'encounter', status: 'not_applicable', required: true },
], 'open');
assert.deepEqual(requiredNotApplicable.incompleteStepIds, ['assessment']);
assert.equal(requiredNotApplicable.canSign, false);

assert.throws(
  () => evaluateClinicalWorkflowReadiness([
    { id: 'missing-dependency', domain: 'review', status: 'pending', required: true, dependsOn: ['unknown'] },
  ], 'open'),
  /depends on unknown step/,
);
assert.throws(
  () => evaluateClinicalWorkflowReadiness([
    { id: 'first', domain: 'encounter', status: 'pending', required: true, dependsOn: ['second'] },
    { id: 'second', domain: 'review', status: 'pending', required: true, dependsOn: ['first'] },
  ], 'open'),
  /dependency cycle/,
);
assert.throws(
  () => evaluateClinicalWorkflowReadiness([
    { id: 'duplicate', domain: 'encounter', status: 'pending', required: true },
    { id: 'duplicate', domain: 'review', status: 'pending', required: true },
  ], 'open'),
  /Duplicate clinical workflow step id/,
);
assert.throws(
  () => evaluateClinicalWorkflowReadiness([], 'open'),
  /at least one configured required step/,
);
assert.throws(
  () => evaluateClinicalWorkflowReadiness([
    { id: 'optional-only', domain: 'encounter', status: 'not_applicable', required: false },
  ], 'open'),
  /at least one configured required step/,
);

console.log('Clinical workflow algorithm contract passed.');
