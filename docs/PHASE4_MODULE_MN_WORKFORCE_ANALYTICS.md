# Phase 4M/N — Workforce, supply chain, facilities and analytics

## 1. Data model

Workforce and operations entities:

- Provider credentials
- Provider privileges
- Staff competencies
- Staff shift assignments
- On-call rosters
- Item master
- Inventory lots
- Recall records
- Preference cards
- Equipment assets
- Bed assignments
- Emergency registrations

Analytics and quality entities:

- Quality measure releases
- Quality measure results
- Patient attribution
- Gap-in-care records
- Deidentified datasets
- Report jobs
- Report access events

## 2. API contracts

### Workforce and operations

- `POST /v1/providers/{id}/credentials`
- `POST /v1/providers/{id}/privileges`
- `POST /v1/staff/{id}/competencies`
- `POST /v1/staff/shifts`
- `POST /v1/on-call-rosters`
- `POST /v1/items`
- `POST /v1/inventory/lots`
- `POST /v1/recalls`
- `POST /v1/preference-cards`
- `POST /v1/equipment/assets`
- `PUT /v1/beds/{id}/assignment`
- `POST /v1/emergency/registrations`

### Analytics and quality

- `POST /v1/quality/measures`
- `POST /v1/quality/results/calculate`
- `POST /v1/quality/results/{id}/submit`
- `POST /v1/attribution`
- `POST /v1/gaps`
- `POST /v1/deidentified-datasets`
- `POST /v1/reports`
- `POST /v1/reports/{id}/access`

## 3. UI hierarchy

```text
Operations
├── Credential / privilege / licensure
├── Staff schedule / fatigue / on-call
├── Competency / training
├── Item master / lots / recall
├── Preference cards / case carts
├── Equipment maintenance
├── Bed board / census / surge
└── Emergency provisional registration

Analytics
├── Quality measure catalog
├── eCQM/MIPS result calculation
├── Attribution
├── Risk stratification
├── Gap-in-care worklist
├── Care-management caseload
├── Deidentification workspace
├── Scheduled reports
└── Report access/export audit
```

## 4. RBAC/ABAC matrix

| Action | Workforce/admin | Clinical leader | Nurse/provider | Supply chain | Security/privacy | Analyst |
|---|---:|---:|---:|---:|---:|---:|
| Credential/privilege | Manage | Approve | View own | No | Oversight | No |
| Staff schedule | Manage | Approve | View assigned | No | Privacy | Operational |
| Competency | Manage | Assess | View own | No | Audit | No |
| Inventory/recall | No | Clinical | Use | Manage | Audit | No |
| Preference card | No | Approve | Use | Prepare | No | No |
| Equipment | No | Clinical | Use | Manage | Audit | No |
| Bed/census/surge | Facility | Clinical | View/assign | No | Audit | Aggregate |
| Emergency register | Registrar | Clinician | Clinician | No | Privacy | No |
| Quality measure | No | Clinical owner | View scoped | No | Privacy | Calculate |
| Deidentified dataset | No | Review | No | No | Approve | Use |
| Report/export | No | Clinical | Scoped | No | Privacy/audit | Governed |

## 5. Audit event catalog

- Credential verification, expiration and suspension
- Privilege approve/deny/revoke
- Competency completion/expiration
- Shift assignment and fatigue-policy action
- On-call roster change
- Item/lot/recall/quarantine/depletion
- Preference-card approval
- Equipment maintenance and quarantine
- Bed assignment/release/surge
- Emergency registration reconcile
- Quality measure activate/calculate/submit
- Attribution change
- Gap create/close
- Deidentified dataset approval/export
- Report schedule, generation, view/download/export/delete

## 6. Safety and compliance rules

### Workforce and operations

- Expired credentials block privileged clinical scope.
- Privileges are facility and effective-period scoped.
- Trainee privileges require supervision rules.
- Fatigue thresholds require local labor and clinical policy approval.
- Controlled inventory cannot be assigned to negative quantity.
- Recall and expired lots are quarantined and cannot be ordinarily issued.
- Equipment overdue for maintenance cannot be used without documented exception.
- Emergency registration remains provisional until reconciled.
- Staff shift assignments preserve unit and break coverage.

### Quality and analytics

- Quality measure release and value-set versions are explicit.
- Numerator/denominator/exclusion logic is reproducible.
- Patient-level measure results require least necessary access.
- Attribution and risk model versions are auditable.
- Gap-in-care lists require purpose and care-manager authorization.
- Deidentified datasets require documented reidentification-risk assessment.
- Small-cell suppression rules apply to exports.
- Report access and export are append-only audited.
- Raw patient data is not mixed into deidentified analytical exports.

## 7. Test cases

### Positive

- Verify and expire provider credential
- Approve facility privilege
- Create staff competency and shift
- Record on-call coverage
- Receive item lot and decrease stock
- Issue recall and quarantine lot
- Approve preference card
- Record maintenance and bed assignment
- Reconcile emergency registration
- Calculate and close quality measure
- Attribute patient and create gap
- Generate deidentified report and audit access

### Negative

- Credential expired but privilege active
- Shift end before start
- Negative lot quantity
- Recalled lot issued
- Equipment overdue for use without exception
- Wrong-patient emergency registration merge
- Quality result missing measure version
- Reidentification risk unapproved dataset
- Small-cell export without suppression
- Report access by unauthorized principal
- Silently mutate quality result or report access

### Safety-critical

- Privilege used after suspension/expiration
- Trainee acts without supervision
- Critical supply missing at procedure
- Recalled implant used
- Equipment used while maintenance failed
- Emergency patient wrong merge
- Risk model uses wrong cohort or version
- Quality gap exposes wrong patient

## 8. Open risks

- Credentialing and licensure rules vary by jurisdiction and facility.
- Fatigue/scheduling policies require labor, clinical and legal review.
- UDI, recall and medical-device data require manufacturer/regulatory feeds.
- Preference cards require sterile-processing and perioperative governance.
- Equipment maintenance depends on manufacturer and regulatory records.
- eCQM/MIPS specifications and reporting dates require annual validation.
- Payer attribution and risk models require contractual and statistical review.
- Deidentification risk thresholds require privacy/statistical approval.
