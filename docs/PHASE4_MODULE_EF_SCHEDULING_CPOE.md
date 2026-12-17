# Phase 4E/F — Scheduling, CPOE and diagnostics

## 1. Data model

Scheduling entities:

- Provider schedules
- Schedule resources
- Waitlists
- Appointment reminders
- Queue entries
- Kiosk check-in

CPOE and diagnostic entities:

- Order reconciliation
- Specimen collection and custody
- Critical-result notifications
- Closed-loop acknowledgment and escalation
- Referral loops
- Interface event tracking

Existing appointment, encounter, service-request and observation tables are reused
for patient, facility, provider, order and result identity.

## 2. API contracts

### Scheduling

- `GET /v1/schedules`
- `POST /v1/appointments`
- `PUT /v1/appointments/{id}/reschedule`
- `POST /v1/appointments/{id}/cancel`
- `POST /v1/waitlist`
- `POST /v1/kiosk/check-in`
- `GET /v1/queues/{facilityId}`
- `POST /v1/queues/{id}/call`
- `POST /v1/appointments/{id}/reminders`

### CPOE and diagnostics

- `POST /v1/orders`
- `POST /v1/order-reconciliations`
- `POST /v1/specimens`
- `PUT /v1/specimens/{id}/custody`
- `POST /v1/results/import`
- `POST /v1/critical-results/{id}/notify`
- `POST /v1/critical-results/{id}/acknowledge`
- `POST /v1/critical-results/{id}/escalate`
- `POST /v1/critical-results/{id}/close`
- `POST /v1/referrals`
- `PUT /v1/referrals/{id}/status`

## 3. UI hierarchy

```text
Scheduling
├── Provider calendar
├── Room/resource calendar
├── Appointment search/create/reschedule
├── Recurring appointment series
├── Waitlist
├── Overbooking review
├── Kiosk check-in
├── Queue board
├── Clinic status
├── Reminders
└── No-show management

CPOE / diagnostics
├── Order entry
├── Order sets
├── Lab / imaging / referral
├── Specimen collection
├── Chain-of-custody view
├── Result reconciliation
├── Critical-result workflow
│   ├── Notify
│   ├── Readback
│   ├── Acknowledge
│   ├── Escalate
│   └── Close
└── Referral loop closure
```

## 4. RBAC/ABAC matrix

| Action | Scheduler | Nurse | Provider | Specialist | Laboratory | Radiology | Patient |
|---|---:|---:|---:|---:|---:|---:|---:|
| View schedules | Yes | Unit scope | Own/assigned | Own/assigned | No | No | Own |
| Book/reschedule | Yes | Yes | Yes | Yes | No | No | Request/self |
| Waitlist | Yes | Yes | Yes | Yes | No | No | Request |
| Overbook | Authorized | No | Authorized | Authorized | No | No | No |
| Kiosk verify | Staff only | Yes | No | No | No | No | Own |
| Queue | Yes | Yes | Yes | Yes | No | No | Own status |
| Create order | No | Protocol | Yes | Yes | Receive | Receive | Refill request |
| Reconcile order | No | Yes | Yes | Yes | Yes | Yes | View own |
| Collect specimen | No | Yes | No | No | Yes | No | No |
| Import result | No | No | No | No | Interface | Interface | View own |
| Critical notification | No | Receive | Receive | Receive | Initiate | Initiate | No |
| Referral close | No | Coordinate | Yes | Yes | No | No | View own |

## 5. Audit event catalog

- Schedule create/change/cancel
- Appointment create/reschedule/cancel/check-in/no-show
- Waitlist add/offer/book/cancel
- Overbooking authorization
- Reminder send/delivery/failure
- Queue call/start/complete/cancel
- Kiosk verification attempt and manual review
- Order create/change/cancel/reconcile
- Specimen collect/receive/reject/custody change
- Result import, reconcile, amend and entered-in-error
- Critical notification, readback, acknowledge, escalate and close
- Referral send/accept/schedule/seen/report/close
- Interface receive/replay/validation/failure

## 6. Clinical-safety rules

### Scheduling

- Appointment end must follow start.
- UTC storage and source/display timezone are explicit.
- DST transitions must use timezone-aware slot calculations.
- Overbooking requires an authorized actor and documented reason.
- Kiosk identity verification requires a separate manual-review fallback.
- No-show must not infer cancellation or destruction of the encounter.
- Waitlist rank is tenant-facility scoped.

### CPOE and diagnostics

- Orders use explicit code system/version and patient/encounter context.
- Draft and active orders must use separate idempotency and version controls.
- Specimen chain-of-custody cannot go backward silently.
- Critical and amended results retain original observation lineage.
- Critical notifications require recipient, channel and readback policy.
- “Sent” is not acknowledgment or closure.
- Escalation requires a closed-loop target and timeout.
- Referral status cannot be marked closed without closure owner/time/reason.
- Interface replay requires source correlation and idempotency protection.

## 7. Test cases

### Positive

- Create timezone-aware appointment
- Reschedule recurring appointment
- Add and offer waitlist candidate
- Authorized overbooking
- Kiosk verify and queue entry
- Create lab order and specimen
- Collect and receive specimen
- Import final critical result
- Notify, readback, acknowledge and close
- Send and close referral loop
- Replay duplicate interface message

### Negative

- Appointment end before start
- Overbooking missing authorization
- Cross-facility resource or patient
- Kiosk identity mismatch
- Duplicate appointment idempotency key
- Specimen accession collision
- Critical result closed before acknowledgment
- Critical readback missing
- Referral closed without reason
- Interface duplicate replay
- Invalid timezone or DST slot

### Safety-critical

- Wrong-patient appointment and order
- Wrong-patient or wrong-specimen accession
- Critical result sent to wrong recipient
- Critical notification never acknowledged
- Escalation timeout ignored
- Replayed result or duplicate closed loop
- Amended result losing original lineage
- Referral report missing or never closed

## 8. Open risks

- Scheduling capacity, recurring rules and overbooking limits require facility policy.
- DST and DST-lag behavior require timezone test fixtures.
- Kiosk identity proofing varies by jurisdiction and facility.
- Critical-result recipient policy and escalation timeout require clinical approval.
- Lab/radiology interfaces require HL7 v2/FHIR conformance and negative testing.
- Referral payer and authorization requirements vary by payer and jurisdiction.
