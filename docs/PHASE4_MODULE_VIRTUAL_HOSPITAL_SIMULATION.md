# Phase 4 Virtual Hospital Simulation

## Scope

This module provides an isolated nursing and clinical-education simulation
environment. It must not be presented as a real-patient EHR or used to store real
patient identifiers.

## Data model

- `ehr.virtual_scenario`
- `ehr.virtual_scenario_version`
- `ehr.virtual_encounter`
- `ehr.adpie_transition`
- `ehr.virtual_sbar_handoff`
- `ehr.virtual_mar_drill`
- `ehr.virtual_deterioration_drill`
- `ehr.virtual_debrief`

## API contracts

| Operation | Contract | Controls |
|---|---|---|
| Create scenario | `POST /v1/virtual/scenarios` | Clinical review and owner |
| Activate scenario | `POST /v1/virtual/scenarios/{id}/activate` | Effective version |
| Start fictional encounter | `POST /v1/virtual/encounters` | FICT MRN, certification, PHI scan |
| Transition ADPIE | `POST /v1/virtual/encounters/{id}/transition` | Learner evidence and state order |
| Submit SBAR | `POST /v1/virtual/encounters/{id}/sbar` | Chart-fact coverage |
| Perform MAR drill | `POST /v1/virtual/encounters/{id}/mar-drills` | Five-rights and response |
| Perform deterioration drill | `POST /v1/virtual/encounters/{id}/deterioration-drills` | Cues, actions, outcome |
| Submit debrief | `POST /v1/virtual/encounters/{id}/debrief` | Human instructor review |

## Separation controls

- Fictional encounter requires `FICT-` MRN format.
- Fictional certification and PHI guard result are explicit.
- Virtual encounter does not reference a real patient record.
- Scenario payload is versioned and reviewed.
- Real-patient chart APIs are not available to the virtual workflow.
- AI feedback is not clinical output without instructor/human review.

## ADPIE and assessment

The virtual encounter follows:

1. Assessment
2. Diagnosis
3. Planning
4. Implementation
5. Evaluation
6. Feedback
7. Completed

Transitions preserve source stage, target stage, evidence and actor.

## Safety drills

### MAR

The MAR drill retains:

- patient
- medication
- dose
- route
- time
- selected response
- correct/incorrect outcome

Barcode success alone is not equivalent to administration.

### Deterioration

The drill retains cues, required actions, unsafe actions, selected actions and outcome.

### SBAR

The SBAR result retains structure, chart-fact coverage and missing facts.

## AI governance

- AI-generated debrief content is a draft.
- Human instructor review is required for clinically significant debrief output.
- AI text cannot alter a learner safety result without traceable evidence.
- Model, prompt and scenario versions must be retained.

## Test cases

Positive:

- Approve scenario version
- Start fictional encounter
- Complete ADPIE transitions
- Submit SBAR
- Complete MAR five-rights drill
- Complete deterioration drill
- Submit reviewed debrief

Negative:

- Encounter missing FICT MRN
- Encounter missing fictional certification
- Real patient identifier in virtual demographics
- Scenario version missing approval
- ADPIE transition out of order
- SBAR status marked evaluated without evaluator
- MAR drill missing five-rights
- Clinically significant debrief without review
- Cross-tenant scenario or learner

Safety-critical:

- Virtual DRIQ or MAR result used against a real patient
- Fictional data copied into a real chart
- Barcode success interpreted as administration
- Deterioration escalation omitted
- AI debrief fabricated clinician action

## Open risks

- Scenario clinical content requires nursing and specialty validation.
- Training performance thresholds require local educational governance.
- Speech/AI features require accessibility and privacy review.
- Learning records require retention and learner-privacy policy.
- Real-patient separation must be enforced at API and database boundaries.
