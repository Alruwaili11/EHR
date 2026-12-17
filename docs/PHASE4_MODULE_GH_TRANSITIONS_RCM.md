# Phase 4G/H — Transitions of care and revenue cycle

## 1. Data model

Transitions entities:

- Transition episodes
- Discharge medication lists
- Care-management registry
- SDOH assessments
- Interpreter requests
- Remote patient data
- Post-discharge outreach

RCM entities:

- Eligibility checks
- Prior authorizations
- Charges
- Claims and claim lines
- Remittances and remittance lines
- Denial appeals
- Patient estimates
- Patient balances
- Patient payments
- Payment plans

Existing coverage, encounter, medication, order, referral and document entities are
reused for continuity and financial lineage.

## 2. API contracts

### Transitions

- `POST /v1/transitions`
- `POST /v1/transitions/{id}/complete`
- `PUT /v1/discharge-medications`
- `POST /v1/care-management/registry`
- `POST /v1/sdoh-assessments`
- `POST /v1/interpreter-requests`
- `POST /v1/remote-patient-data`
- `POST /v1/post-discharge-outreach`

### RCM

- `POST /v1/eligibility/check`
- `POST /v1/prior-authorizations`
- `POST /v1/charges`
- `POST /v1/claims/scrub`
- `POST /v1/claims/submit`
- `POST /v1/remittances/import`
- `POST /v1/remittances/{id}/reconcile`
- `POST /v1/appeals`
- `POST /v1/patient-estimates`
- `POST /v1/patient-payments`
- `POST /v1/payment-plans`

## 3. UI hierarchy

```text
Transitions
├── Admission / transfer / discharge episode
├── Medication reconciliation
├── Order reconciliation
├── Discharge summary and medication list
├── Care-management registry
├── SDOH screening and referrals
├── Interpreter requests
├── Remote patient data review
└── Post-discharge outreach

Revenue cycle
├── Eligibility
├── Prior authorization
├── Charge capture
├── Coding assistance
├── Claim scrub/submit
├── 835 remittance
├── Denials and appeals
├── Patient estimate
├── Balance and payment
├── Financial assistance
└── Payment plan
```

## 4. RBAC/ABAC matrix

| Action | Nurse | Provider | Care manager | Billing | Coder | Patient | Privacy |
|---|---:|---:|---:|---:|---:|---:|---:|
| Admission/transfer/discharge | Yes | Approve | Coordinate | No | No | View own | Review |
| Medication reconciliation | Yes | Approve | Review | No | No | Provide own | No |
| Discharge summary | Yes | Sign | Coordinate | No | No | View own | Review |
| SDOH/interpreter/RPM | Yes | Review | Yes | No | No | Own | Sensitive scope |
| Post-discharge outreach | Yes | Review | Yes | No | No | Own | No |
| Eligibility/authorization | No | Clinical | Coordinate | Yes | No | Own | No |
| Charge/coding | No | Document | No | Yes | Yes | View own | No |
| Claim submit | No | Sign clinical | No | Yes | Review | No | No |
| 835 reconcile | No | No | No | Yes | No | No | Audit |
| Appeal | No | Clinical evidence | No | Yes | Coder | No | Review |
| Estimate/payment | No | No | No | Yes | No | Own | No |

## 5. Audit event catalog

- Admission, transfer and discharge actions
- Medication and order reconciliation
- Discharge summary and medication list changes
- Referral and care-manager registry changes
- SDOH, interpreter and patient-generated data access
- Outreach attempt/completion
- Eligibility 270/271 request and response
- Prior authorization submit/decision/appeal
- Charge create/void and coding audit
- Claim scrub, submit, reject and void
- 835 receive, reconcile and exception
- Appeal submit and decision
- Patient estimate, payment and plan action

## 6. Clinical-safety rules

### Transitions

- Discharge requires medication reconciliation in the transition workflow.
- Order reconciliation remains explicit at admission, transfer and discharge.
- Discharge medication disposition is not inferred from a prior order.
- Referral status cannot be closed without report or documented closure reason.
- Outreach attempts retain patient and assigned-care-manager provenance.
- Remote patient data is not interpreted as a clinical result without review.
- SDOH and interpreter fields require sensitive-category and language controls.

### RCM

- Charge units and amounts must be positive/zero as applicable.
- Claim totals must reconcile to claim lines.
- Submitted claims cannot be silently altered.
- 835 remittance lines must retain claim/line and adjustment provenance.
- Unmatched remittances remain exception work items.
- Appeals retain supporting evidence and decision lineage.
- Patient estimates disclose assumptions and payer/financial uncertainty.
- Payment reversals are append-only corrections.

## 7. Test cases

### Positive

- Admission transition with reconciliation
- Transfer with handoff and medication reconciliation
- Completed discharge with medication list
- Care registry enrollment and outreach
- SDOH assessment and interpreter request
- RPM data review
- Eligibility active response
- Prior authorization approval
- Charge capture and claim scrub
- 837 submission
- 835 reconciliation
- Denial appeal
- Patient estimate/payment/payment plan

### Negative

- Discharge without medication reconciliation
- Negative charge or payment
- Submitted claim altered in place
- Claim line with invalid unit or amount
- 835 unmatched claim line
- Payment plan negative or missing dates
- Cross-tenant patient or payer
- Reversed payment silently overwriting posted payment
- Remote patient data review missing actor

### Safety-critical

- Wrong-patient discharge medication list
- Stopped medication continuing into discharge
- Missing allergy/interaction context at discharge
- Discharge without closed follow-up/referral
- Clinical claim data inconsistent with encounter
- Unauthorized payer data or member identifier access

## 8. Open risks

- State/payer/federal billing rules and CMS-1500/837 versions require validation.
- Eligibility, authorization and remittance formats vary by payer and clearinghouse.
- 270/271, 837 and 835 implementations require conformance testing.
- Payer contract and fee schedules require local data-governance approval.
- Good-faith estimates vary by jurisdiction and service setting.
- Financial assistance rules require legal and compliance review.
