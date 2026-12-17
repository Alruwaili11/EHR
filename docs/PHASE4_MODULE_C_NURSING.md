# Phase 4C — Nursing care delivery

## 1. Data model

Module C adds the following tenant-isolated entities:

- `nursing_assessment`
- `risk_assessment`
- `care_plan`
- `nursing_note`
- `mar_administration`
- `intake_output`
- `nursing_weight`
- `wound_assessment`
- `nursing_handoff`
- `nursing_education_record`
- `nursing_discharge_plan`
- `nursing_task`
- `device_line`
- `isolation_precaution`
- `restraint_episode`

The MAR uses a separate immutable administration outcome record. Barcode success,
scanning or medication selection does not automatically establish administration.

## 2. API and service contracts

| Operation | Contract | Required controls |
|---|---|---|
| Create assessment | `POST /v1/nursing-assessments` | Encounter, type, due time, provenance |
| Complete reassessment | `PUT /v1/nursing-assessments/{id}/complete` | Signature, schedule, cosign policy |
| Create risk assessment | `POST /v1/risk-assessments` | Instrument version, score, escalation |
| Create/revise care plan | `POST/PUT /v1/care-plans/{id}` | Goal, interventions, evaluation lineage |
| Sign nursing note | `POST /v1/nursing-notes/{id}/sign` | Author, immutable hash, cosign |
| Record MAR outcome | `POST /v1/mar/{scheduledDoseId}/outcomes` | Five-rights, barcode, actor, timestamp |
| Record I/O | `POST /v1/intake-output` | Quantity, unit, observation time |
| Record weight | `POST /v1/nursing-weights` | Source, unit, clinician/source provenance |
| Record wound | `POST /v1/wound-assessments` | Location, measurements, photo provenance |
| Transfer handoff | `POST /v1/nursing-handoffs` | SBAR, recipients and readback |
| Record education | `POST /v1/nursing-education` | Language, teach-back, barrier |
| Create discharge plan | `POST /v1/nursing-discharge-plans` | Follow-up, referrals, reconciliation |
| Assign task | `POST /v1/nursing-tasks` | Priority, due time, assignment |
| Insert/remove line | `POST/PUT /v1/device-lines/{id}` | Dates, operator, removal reason |
| Start/end isolation | `POST/PUT /v1/isolation-precautions/{id}` | Ordering clinician, reason |
| Restraint workflow | `POST/PUT /v1/restraint-episodes/{id}` | Order, placement, monitoring, release |

Mutation APIs use tenant context and idempotency for repeatable clinical actions.
MAR corrections create correction lineage and never overwrite prior outcomes.

## 3. UI screens and hierarchy

```text
Nursing workspace
├── Admission / initial assessment
├── Shift assessment
├── Focused body-system reassessment
├── Risk instruments
│   ├── Morse / Braden / VTE / sepsis
│   ├── Suicide / withdrawal / delirium
│   └── Fall / mobility / nutrition
├── Vital signs and score escalation
├── Intake / output / fluid balance / weights
├── MAR
│   ├── Scheduled / PRN / held / refused / missed / late
│   ├── Barcode and five-rights verification
│   └── PRN effectiveness
├── Nursing notes and shift summaries
├── SBAR handoff and readback
├── Care plans
├── Nursing task list / shift census / acuity / workload
├── Wounds / ostomy / drains / device lines
├── Isolation / restraint monitoring
├── Education / referrals / discharge plan
└── Escalation and follow-up
```

## 4. RBAC/ABAC matrix

| Action | Nurse | Charge nurse | Provider | Resident | Pharmacist | Patient/proxy | Admin |
|---|---:|---:|---:|---:|---:|---:|---:|
| Admission/shift assessment | Yes | Yes | Review | Supervised | No | View own | No |
| Risk assessment | Yes | Yes | Review | Supervised | No | View own | No |
| Care plan | Yes | Yes | Approve/revise | Supervised | No | View own | No |
| Nursing note | Yes | Yes | Review | Supervised | No | View own | No |
| MAR administration | Yes | Yes | Witness as assigned | Supervised | Review | No | No |
| Held/refused/missed | Yes | Yes | Review | Supervised | Review | No | No |
| I/O and weight | Yes | Yes | Review | Supervised | No | Limited own | No |
| Wounds/device/line | Yes | Yes | Review | Supervised | No | View own | No |
| Handoff/readback | Sender/receiver | Coordinate | Receive | Supervised | No | No | No |
| Discharge plan | Coordinate | Yes | Approve | Supervised | Medication review | View own | No |
| Isolation restraint | Protocol | Yes | Order/review | Supervised | No | No | No |
| Nursing tasks | Assigned | Assign/coordinate | Review | Assigned | No | No | No |

## 5. Audit event catalog

- Assessment create, revise, sign and overdue/reassigned state
- Risk instrument version, score and escalation
- Care-plan goal/intervention/evaluation/revision
- Nursing note sign/addendum/error
- Scheduled, administered, held, refused, missed and late dose
- Barcode scan and five-rights verification
- MAR correction and PRN effectiveness
- I/O, weight and fluid-balance calculation
- Wound/device/line/isolation/restraint changes
- Handoff readback and escalation
- Education and teach-back outcome
- Discharge-plan and referral changes
- Task assignment, completion, decline and reassignment

No medication payload, barcode identifier or clinical note body belongs in audit metadata.

## 6. Clinical-safety rules

### Assessments and scores

- Instrument name and version must be explicit.
- Missing required responses produce incomplete status, not normal.
- Late or overdue reassessment is escalated according to policy.
- NEWS/MEWS-style thresholds require local clinical approval.
- Pain reassessment follows the policy time interval.

### MAR

- An outcome cannot be inferred from barcode success.
- Administered outcome requires patient, medication, dose, route and time verification.
- Held, refused, missed and late doses require explicit reason or policy workflow.
- High-risk doses require appropriate second-person or witness policy.
- PRN medication requires effectiveness reassessment.
- MAR corrections preserve original outcome and reason.
- Scheduled time, administered time and late/missed state remain distinct.

### Care and handoff

- Handoff requires sender, receiver and readback for accepted/completed status.
- Escalation targets and acknowledgment require closed-loop tracking.
- Care-plan revision retains previous versions and evaluation lineage.

### I/O and weights

- Units are explicit and conversion is audited.
- Negative intake/output values are denied.
- Weights require nonzero quantity and source/unit.

### Wounds and devices

- Wound photo provenance and malware status are required for scanned objects.
- Device insertion/removal dates and operators remain immutable history.
- Isolation and restraint workflows require order, monitoring and review.

### Discharge

- Medication reconciliation must be complete before discharge plan completion.
- Follow-up timing is required for required follow-up.
- Referrals and patient education remain open-loop items until acknowledged or completed.

## 7. Test cases

### Positive

- Complete admission and shift assessments
- Generate Morse/Braden-style risk with approved instrument version
- Escalate high-risk assessment
- Create, evaluate and revise care plan
- Sign nursing note
- Administer MAR dose with all five rights
- Record held/refused/missed/late outcomes
- Correct MAR outcome with lineage
- Record I/O and fluid balance
- Record wound and device insertion/removal
- Complete SBAR handoff with readback
- Complete patient education and teach-back
- Create discharge plan with follow-up
- Start/end isolation

### Negative

- Administered MAR dose missing one or more five-right checks
- Negative I/O quantity
- Missing risk instrument version
- Completed handoff missing readback
- Completed nursing task missing actor/time
- Discharge plan requiring follow-up with no date
- Removed device preceding insertion
- MAR outcome mutation without correction record
- Cross-tenant patient/task/assessment access

### Safety-critical

- Wrong-patient MAR attempt
- Barcode scan for wrong medication
- Missed dose with no escalation
- Late dose with no reason
- Unsigned or stale medication order
- High fall risk with no reassessment or escalation
- Sepsis/escalation score missing or incomplete
- Restraint without order or monitoring
- Handoff omits critical allergy or medication
- Missing discharge medication reconciliation

## 8. Open risks

- NEWS/MEWS, Morse, Braden and local escalation thresholds require clinical approval.
- Nursing scope, witness, restraint and isolation rules vary by jurisdiction.
- Barcode scanner, MDM and printer integrations require environment validation.
- Workload and acuity formulas require staffing governance and union/regulatory review.
- Wound photos and de-identification controls require storage policy approval.
- Device/line interoperability and UDI interfaces remain separate implementations.
- PRN reassessment windows and late-dose windows require facility policy.
