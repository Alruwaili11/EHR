# Phase 4A — Foundation, identity and record integrity

## 1. Data model

New schema entities:

- `ehr.patient_demographic_history`
- `ehr.empi_match_candidate`
- `ehr.chart_correction_request`
- `ehr.record_amendment`
- `ehr.legal_medical_record_scope`
- `ehr.patient_access_request`
- `ehr.accounting_of_disclosure`

Existing identity entities are reused:

- Patient names and identifiers
- Patient contacts and relationships
- Match reviews and merge events
- Consent and accounting workflows
- Audit event and break-glass records

The schema preserves source identifiers and immutable history. Demographic changes,
EMPI candidates, disclosure accounting and append-only identity history use revision
or append-only records rather than destructive updates.

## 2. API and service contracts

| Operation | Contract | Required controls |
|---|---|---|
| Patient search | `POST /v1/patients/search` | Tenant, purpose, facility, MFA where required |
| Patient create | `POST /v1/patients` | Emergency or standard registration, provenance |
| Demographic update | `PATCH /v1/patients/{id}` | Optimistic version, reason, audit, history |
| Match review | `POST /v1/empi/reviews/{id}/decision` | Independent reviewer, rationale, confidence |
| Merge proposal | `POST /v1/empi/merges` | Match review, self-approval prevention |
| Merge approval | `POST /v1/empi/merges/{id}/approvals` | Independent second approver |
| Merge execution | `POST /v1/empi/merges/{id}/execute` | Completed approvals, snapshot, audit |
| Merge reversal | `POST /v1/empi/merges/{id}/reverse` | Authorized reversal role, full lineage |
| Correction request | `POST /v1/record-corrections` | Target resource, reason, legal record policy |
| Correction decision | `POST /v1/record-corrections/{id}/decision` | Separation of duties |
| Amendment | `POST /v1/record-amendments` | Target, content hash, cosign policy |
| Access request | `POST /v1/patient-access-requests` | Identity verification, SLA, fee review |
| Disclosure accounting | `POST /v1/accounting-of-disclosures` | Exception and recipient validation |

Mutation APIs must use idempotency keys, return `409` for stale versions, and never
return more patient information than the caller is authorized to receive.

## 3. UI screens and hierarchy

```text
Registration
├── Identity entry
├── MRN and source identifier entry
├── Demographic comparison
├── Emergency registration mode
└── Create / reconcile action

EMPI duplicate queue
├── Masked candidate list
├── Side-by-side demographic evidence
├── Algorithm rationale and confidence
├── Candidate disposition
├── Merge proposal and approvals
└── Reversal / audit history

Record integrity
├── Correction request
├── Target resource preview
├── Amendment or addendum editor
├── Cosign and approval
├── Legal medical record scope
└── Patient access / disclosure tracking
```

UI safety requirements:

- Two identifier confirmation for high-risk chart association
- Mask identifiers until authorized patient search is complete
- Clearly distinguish merge, correction and addendum actions
- Do not present automatic merge as “guaranteed match”
- Display loaded legal-record and disclosure categories
- Never allow a chart action without tenant and patient context
- Record all proxy and emergency access actions visibly

## 4. RBAC/ABAC matrix

| Action | Nurse | Provider | Registrar | Privacy officer | Auditor | Patient | Proxy | Security/admin |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Patient search | Care context | Care context | Facility scope | Privacy scope | Read-only | Own | Scoped | No clinical scope |
| Demographic create/update | Limited | Limited | Yes | Limited | No | Limited own fields | No | No |
| Match review | No | Review | Review | Review | Read-only | No | No | No |
| Merge proposal | No | Clinical review | Yes | Oversight | Read-only | No | No | No |
| Independent approval | No | Independent | Independent | Independent | No | No | No | No |
| Merge reversal | No | No | No | Yes | Read-only | No | No | Yes with separation |
| Record correction | Nursing scope | Yes | Administrative | Legal review | Read-only | Request only | Request limited | No |
| Amendment/addendum | Nursing scope | Yes | No | Legal review | Read-only | Request/correct | Scoped | No |
| Access request | No | No | Routing | Manage | Read-only | Own | Scoped | No |
| Disclosure accounting | No | Care disclosure | Administrative | Manage | Read-only | Own copy | Scoped | No |

ABAC inputs include tenant, facility, unit, encounter relationship, purpose of use,
patient age/capacity, consent, sensitive category, session MFA, device risk and
break-glass state.

## 5. Audit event catalog

Required events include:

- Patient search, chart open and chart close
- Registration and demographic revision
- Match candidate generation and review disposition
- Merge proposal, approval, execution and reversal
- Merge approval self-approval attempt
- Correction request, review and implementation
- Amendment, addendum, cosign and entered-in-error
- Legal-record policy activation or retirement
- Patient access request and decision
- Accounting-of-disclosure record and amendment
- Proxy relationship and consent changes
- Emergency registration reconciliation
- Failed audit-write attempt

Audit metadata must contain no raw demographics, names, identifiers, note bodies or
clinical payload. Resource references must use opaque tenant-scoped IDs.

## 6. Clinical and legal safety rules

### EMPI

- Exact identifiers require assigning authority, identifier type and active status.
- Name/address-only evidence cannot produce an automatic merge.
- Low confidence or conflicting twins/shared-household candidates require review.
- Automatic merge requires a governed threshold plus compatible evidence, never score alone.
- Merge requires two independent approvers and no self-approval.
- Merge execution creates a reversible snapshot and immutable lineage.
- Emergency registrations remain provisional until reconciled.

### Chart integrity

- Signed records are immutable.
- Corrections and addenda preserve original content and lineage.
- Entered-in-error records remain discoverable and auditable.
- Amendment content must be hash-bound to the target resource.
- Late entries and trainee signatures require cosign rules.
- Legal-record scope is effective-dated and policy-versioned.

### Patient access

- Identity verification is mandatory before release.
- Request due dates require jurisdiction-specific schedule configuration.
- Transmission destination requires verified authority.
- Denials and fees require documented legal review.
- Correction requests are separated from automatic modification.

### Proxy

- Proxy access is relationship-specific, scoped and effective-dated.
- Minor, capacity and sensitive-category rules require legal configuration.
- Proxy revocation is immediate and audited.

## 7. Test cases

### Positive

- Create and update patient demographics with version and history.
- Generate match candidate evidence and review disposition.
- Propose merge with valid match review.
- Require two distinct approvers.
- Execute merge and preserve source identity facts.
- Reverse merge and restore visibility lineage.
- Create addendum to signed record.
- Create and complete patient access request.
- Record disclosure and amendment.

### Negative

- Cross-tenant patient search or merge
- Name/address-only automatic merge
- Self-approval
- Low-confidence merge without human review
- Stale demographic update
- Unauthorized proxy
- Reversible merge with missing snapshot
- Amendment mutation after signing
- Append-only history update/delete
- Disclosure missing recipient or purpose
- Access request without identity verification

### Safety-critical

- Twins with shared household details
- Same name plus no compatible identifiers
- Wrong-patient prevention for high-risk actions
- Emergency registration reconciliation
- Failure to write audit event
- Audit sink unavailable
- Merge proposed while one patient is legally restricted
- Chart correction targeting wrong resource
- Patient access request for Part 2 or minor-sensitive record

## 8. Open risks and review requirements

- EMPI thresholds require local validation and periodic false-match monitoring.
- Demographic normalization and language requirements need jurisdictional review.
- Merge retention, source-identifier precedence and reversibility need legal approval.
- 42 CFR Part 2, minor, capacity and behavioral health restrictions require
  case-specific policy enforcement.
- Access-request deadlines and fees vary by jurisdiction and contract.
- Accounting-of-disclosures exclusions and exceptions require legal review.
- External audit immutability and KMS/hash checkpoint service remains a production
  prerequisite.
- The UI must undergo wrong-patient and accessibility testing before release.
