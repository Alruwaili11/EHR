# Phase 4B — Clinical core

## 1. Data model

Core clinical tables already provide problems, allergies, medication statements,
medication orders, reconciliation, service requests, observations and documents.
Module B adds or strengthens:

- `ehr.clinical_note`
- `ehr.clinical_note_revision`
- `ehr.note_template`
- `ehr.order_set`
- `ehr.immunization`
- `ehr.advance_directive`
- `ehr.code_status`
- `ehr.medication_safety_check`
- `ehr.cds_decision`
- Pediatric, high-alert and verified-weight fields on medication orders

Signed clinical records retain original content hashes and explicit revision lineage.
Addenda use new records or revisions rather than rewriting signed data.

## 2. API and service contracts

| Operation | Contract | Required controls |
|---|---|---|
| Create note | `POST /v1/notes` | Author, encounter, template version, idempotency |
| Save draft revision | `POST /v1/notes/{id}/revisions` | Optimistic version, copy-forward provenance |
| Sign note | `POST /v1/notes/{id}/sign` | Signing identity, MFA as required, immutable hash |
| Cosign note | `POST /v1/notes/{id}/cosign` | Supervision relationship |
| Amend note | `POST /v1/notes/{id}/addenda` | Original preservation and reason |
| Update problem | `PUT /v1/problems/{id}` | Clinical status, verification, audit |
| Update allergy | `PUT /v1/allergies/{id}` | Reaction, severity and verification |
| Create medication order | `POST /v1/medication-orders` | Dose, unit, route, indication, safety checks |
| Reconcile medications | `PUT /v1/medication-reconciliations/{id}` | Admission/transfer/discharge context |
| Create order set | `POST /v1/order-sets` | Versioned governance and clinical approval |
| Create immunization | `POST /v1/immunizations` | Lot, dose, occurrence and reporting status |
| Update directive | `PUT /v1/advance-directives/{id}` | Document provenance and witness |
| Update code status | `PUT /v1/code-statuses/{id}` | Clinician verification and effective time |
| Evaluate CDS | `POST /v1/cds/evaluate` | Rule/model/prompt version, patient context |

Writes must use idempotency keys for order and note creation, and stale versions
must return a conflict rather than silently overwriting clinical facts.

## 3. UI screens and hierarchy

```text
Clinical chart
├── Problem list
├── Allergies
├── Medications
├── Immunizations
├── Clinical notes
│   ├── SOAP / progress / consult / procedure / discharge
│   ├── Template and structured fields
│   ├── Copy-forward provenance
│   └── Sign / cosign / addendum
├── Advance directives
├── Code status
├── Orders and order sets
└── Safety decisions
    ├── Allergy / interaction / duplicate
    ├── Dose range / pediatric
    └── Override reason
```

UI requirements:

- Patient identity confirmation for high-risk medication and note actions
- Explicit copy-forward and copy-paste indicators
- Unit and route never inferred for pediatric or high-alert orders
- Hard-stop alerts require an approved action or policy reason
- Template and order-set versions are visible
- Signed content is visibly immutable
- New addenda are explicit and linked to the original

## 4. RBAC/ABAC matrix

| Action | Resident | Provider | Specialist | Nurse | Pharmacy | Patient/proxy | Admin |
|---|---:|---:|---:|---:|---:|---:|---:|
| Create/draft note | Yes | Yes | Yes | Nursing scope | No | No | No |
| Sign note | Cosign required | Yes | Yes | Nursing scope | No | No | No |
| Addendum/correction | Draft | Yes | Yes | Nursing scope | No | Request | No |
| Update problem/allergy | Draft | Yes | Yes | Verify protocol | No | Request | No |
| Medication order | Propose/cosign | Yes | Yes | No | Dispense | Refill request | No |
| Medication reconciliation | Supervised | Yes | Yes | Yes | Review | Provide list | No |
| Immunization | Supervised | Yes | Yes | Protocol scope | No | Portal view | No |
| Directive/code status | No | Yes | Yes | Document protocol | No | Own | No |
| Template/order-set approval | No | Clinical | Clinical | Workflow | Pharmacy review | No | Configuration |
| CDS override | Supervised | Yes | Yes | Protocol scope | Pharmacist | No | No |

## 5. Audit event catalog

- Note draft, revision, copy-forward, sign, cosign, addendum and error
- Problem and allergy create, verify, amend and entered-in-error
- Medication order create, change, cancel, stop and reconcile
- Dose safety check and override
- Drug-allergy, drug-drug, duplicate and high-alert decision
- Template and order-set draft, submission, approval and activation
- Immunization create, correction and registry submission
- Advance directive and code-status create/change
- CDS rule/model/prompt evaluation and human review
- Alert fatigue or override category

No medication, allergy or note payload belongs in audit metadata.

## 6. Clinical-safety rules

### Documentation

- Signed notes cannot be updated in place.
- Addenda preserve target and original content hashes.
- Trainees require cosign rules for controlled note types.
- Copy-forward and copy-paste must be detected and made visible.
- Templates and order sets require versioned clinical approval.
- Clinical note text requires PHI-safe storage and audit.

### Medications

- Dose quantity requires explicit unit and route.
- Pediatric and high-alert orders require verified weight and approved rules.
- Pediatric dose rules require a verified weight, source and verifier.
- RxNorm/NDC and allergy checks must run before active order status.
- Hard-stops require remediation or an approved override workflow.
- Overrides are append-only and linked to rule, patient, order and actor.
- Duplicate and interaction alerts retain rule/model version and evidence.

### Problems and allergies

- Clinical and verification status are explicit.
- Allergy reaction and severity remain structured.
- Entered-in-error records are retained and never silently deleted.
- Problem resolution requires effective date and reason where policy requires.

### Immunizations

- Completed administrations require occurrence time and dose.
- Lot/expiration provenance is retained.
- Registry status and submission errors are tracked without invented codes.
- Historical immunization imports retain source and reconciliation status.

### CDS and AI

- Every rule and model has approved release and effective version.
- Predictive or AI output requires regulatory classification decision.
- Human review is mandatory where the feature explicitly requires it.
- AI text is not a final clinical statement without human attestation.
- PHI is redacted or governed before external model calls.
- CDS decisions include provenance, source data hash and known limitations.

## 7. Test cases

### Positive

- Sign SOAP note and append addendum
- Cosign trainee note
- Save copy-forward note with source lineage
- Create pediatric medication with verified weight
- Run allergy and interaction safety checks
- Approve and activate note template
- Approve and activate order set
- Import and reconcile immunization
- Create active advance directive and code status
- Generate evidence-based CDS decision

### Negative

- Update signed note without addendum
- Sign note without author
- Cosign by the original author
- Pediatric order missing weight
- Medication dose missing unit or route
- Negative or zero dose
- Completed immunization missing occurrence or dose
- Inactive template or order-set use
- Medication safety override missing reason or actor
- CDS output outside approved rule or model version
- Cross-tenant note or medication lookup

### Safety-critical

- Wrong-patient medication order
- High-alert drug with missing allergy information
- Pediatric weight mismatch or stale weight
- Duplicate active medication
- Drug-drug and drug-allergy conflict
- Copy-forward of stale allergy or problem
- CDS hallucination or omitted clinically significant finding
- Hard-stop bypass
- Amended result or late result retaining incorrect original lineage

## 8. Open risks

- Drug knowledge and dose-range integrations require licensed, versioned services.
- FHIR mapping and US Core/USCDI profile versions require conformance testing.
- CDS and AI functions require feature-specific FDA device-boundary review.
- Pediatric weights and dosing rules require local formulary and clinical approval.
- E-prescribing/EPCS integration is not yet implemented.
- Registry, public-health and immunization reporting rules vary by jurisdiction.
- Template and order-set governance requires clinical committee ownership.
- CDS false positives and alert fatigue need measured thresholds.
