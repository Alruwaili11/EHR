# Phase 5 — Integration, migration, validation and go-live

## 1. Scope and assumptions

- This phase does not claim certification or regulatory approval.
- The repository contains no candidate source application; no source schema or data
  was available for a source-specific ETL.
- OpenMRS, OHC CARE, LibreHealth and adjacent projects remain references only until
  license, security, clinical-safety and maintainability review is complete.
- The cutover plan applies to a US acute-care/ambulatory initial deployment.
- Jurisdiction, facility, state, payer, EHR vendor and interface requirements must
  be confirmed before configuration and release.

## 2. Integration architecture

### Synchronous channels

| Integration | Protocol/profile | Validation requirement |
|---|---|---|
| FHIR API | FHIR R4, US Core, USCDI-pinned | SMART authorization, Inferno/Touchstone-style conformance |
| SMART applications | OAuth/OIDC | Redirect allowlist, scopes, tenant context, PKCE |
| C-CDA | C-CDA validation package | Template, section, terminology and document integrity |
| Direct messaging | XDR/XDM or approved Direct service | Trust, certificates, encryption and delivery accountability |
| HL7 v2 | Trading-partner version/specification | MLLP/TLS, ACK/NACK, duplicates, sequence and replay |
| HIE/XDS | Regional implementation | XDS metadata, consent, access and reconciliation |
| Labs/imaging | Lab/radiology implementation | Chain of custody, result reconciliation and critical closure |
| Pharmacy | Surescripts/EPCS and interface design | NDC/RxNorm, identity/MFA, refill and dispensing feedback |
| Immunization/public health | Jurisdiction-specific profile | Registry acknowledgment and rejection reconciliation |
| Payers | 270/271, 276/277, 278, 835, CMS-1500/837 | Trading-partner validation, scrub, remittance matching |

### Asynchronous channels

- Use durable broker delivery with a transactional outbox.
- Assign one idempotency key per interface event or replay operation.
- Store external message ID, payload hash, correlation ID and partner ID.
- Separate transport acknowledgment from clinical acknowledgment.
- Place malformed messages in a manual-review/error queue.
- Replay creates a linked replay event and never silently overwrites clinical data.
- Interface owners receive metrics for backlog, retries, errors, dead letters,
  duplicates and reconciliation lag.

## 3. Migration control framework

### Source discovery

Create and approve:

1. Source system inventory and data owner.
2. Schema/data dictionary and sample data.
3. Interface and batch inventory.
4. Data residency and retention constraints.
5. Record-of-truth matrix.
6. Source quality profile and sensitive-data classification.
7. Source license and reuse authorization.

### Mapping and transformation

For each entity, retain:

- Source system, table, record ID and extraction time
- Source row/version and transformation version
- Target tenant/facility/patient/encounter
- Terminology system, release, code and display
- Unit mapping and conversion formula
- Original value where conversion or status inference occurs
- Rejection reason and unresolved item
- Reconciler and sign-off

Never silently convert or infer:

- Units or pediatric dosing
- Allergies or allergy severity
- Result final/amended/corrected/entered-in-error status
- Medication active/discontinued/entered-in-error status
- Patient merge decisions
- Consent category or redisclosure authorization
- Offline data authority
- Interface sent/received/acknowledged/closed state

### Migration sequence

1. Tenant/facility, providers and locations.
2. Patients, identifiers and EMPI candidates.
3. Names, contacts and relationships.
4. Coverage and payer identity facts.
5. Encounters, appointments and legal-record scopes.
6. Problems, allergies and medication facts.
7. Orders, specimens, observations and documents.
8. Consent and proxy relationships.
9. Nursing, MAR, care plans, risks and handoffs.
10. Referrals, critical-result workflows and open tasks.
11. Specialty, RCM, portal and analytics facts.
12. Audit, interface and reconciliation evidence.

### Coexistence

Define one writer of truth for every record type. Until cutover:

- preserve writes in both systems if required;
- route interface ACKs to a reconciliation service;
- assign a source-of-truth by facility, encounter and record type;
- quarantine duplicate, stale or out-of-order records;
- reconcile writes at cutover and preserve provenance;
- prohibit dual uncontrolled patient merge or medication changes.

## 4. Semantic reconciliation

Each migration run must calculate:

| Reconciliation | Required evidence |
|---|---|
| Patient/identifier | source count, target count, exact source mapping, duplicate/merge review |
| Demographics | source/target comparison and exception list |
| Encounters | source/target counts, lineage and wrong-patient audit |
| Problems/allergies | code/status/reaction/verification reconciliation |
| Medication | order/statement reconciliation, dose/unit/route/status and pharmacy lifecycle |
| Labs/results | specimen, status, critical flag and amendment lineage |
| Documents | object hash, MIME type, malware status and signed lineage |
| Consent/proxy | category, scope, effective period, revocation and sensitive category |
| Nursing/MAR | schedule, actual dose, outcome, five-rights evidence and corrections |
| Interfaces | receive/send/ACK/error/replay/reconciliation state |
| Billing | charge/claim/ERA totals and line-level matching |
| Audit | event completeness and tenant/facility attribution |

Row count reconciliation is insufficient. Clinical, HIM, nursing and pharmacy owners
must sign each safety-critical reconciliation.

## 5. Validation and test evidence

### Safety-critical regression

Mandatory before cutover:

- Wrong-patient and wrong-chart prevention
- EMPI duplicates, twins, shared address and merge/unmerge
- Medication/allergy, drug-drug and duplicate checks
- Pediatric dose/unit/route/weight checks
- MAR five-rights and held/refused/missed/late outcomes
- Signed note, cosign and addendum behavior
- Critical-result notification/readback/acknowledge/escalate/close
- Consent/Part 2/minor/proxy restrictions
- Interface malformed, duplicate, replay and out-of-order behavior
- Offline conflict and reconciliation
- Break-glass activation and post-hoc review
- Audit tamper and missing-event tests

### Required test layers

1. Unit and domain tests.
2. Database/RLS tenant-isolation tests.
3. API contract and authorization tests.
4. Interface conformance tests.
5. Clinical workflow/UAT with clinician sign-off.
6. Load, surge and failover tests.
7. Accessibility and browser/device tests.
8. Security/SAST/DAST/dependency/penetration tests.
9. Backup restore and key recovery tests.
10. Migration rehearsal and data-quality reconciliation.
11. Downtime drill and paper reconciliation.
12. Vendor exit and export validation.

## 6. Cutover runbook

### T-minus actions

- approve source-of-truth matrix;
- freeze and communicate interface changes;
- confirm backup and rollback snapshots;
- verify license and terminology releases;
- validate emergency/downtime forms;
- verify support, staffing and escalation rosters;
- complete clinical, pharmacy, nursing and HIM UAT;
- complete data and interface reconciliation;
- document go/no-go evidence.

### Cutover steps

1. Stop or freeze source writes at the approved boundary.
2. Execute the final delta migration.
3. Run patient/encounter/medication/allergy/result/consent reconciliation.
4. Activate controlled interface routing.
5. Enable a read-only consistency window where needed.
6. Verify tenant, identity, MFA and break-glass controls.
7. Open a facility/module-specific smoke-test window.
8. Obtain clinical and technical go/no-go confirmation.
9. Open the first limited production cohort.
10. Begin hypercare and continuous reconciliation.

### Stop criteria

Stop cutover if:

- patient or EMPI identity reconciliation is unresolved;
- medication/allergy/dose data is ambiguous or incomplete;
- critical-result routing or acknowledgment cannot be demonstrated;
- legal-record or consent restrictions cannot be enforced;
- interface replay or ACK/reconciliation is unavailable;
- audit events are missing or cannot be verified;
- restore or rollback cannot be executed;
- safety-critical UAT remains failed;
- RLS or tenant isolation test fails.

### Rollback

Rollback is not a database-only operation. It must include:

- original source routing;
- interface partner notification;
- coexistence write reconciliation;
- queued and in-flight event handling;
- patient/encounter/medication document lineage;
- audit and legal-record preservation;
- clinical and operational communication;
- owner, trigger and time limit.

Every rollback exercise must prove source writes created during coexistence can be
preserved and reconciled.

## 7. Go-live decision and governance

Required approval is documented from:

- Clinical leadership
- Nursing leadership
- Pharmacy
- HIM/records
- Privacy
- Security
- Legal/compliance
- Operations
- Data governance
- Accessibility
- Interface owners
- Payer/interoperability partners
- Independent clinical and security reviewers

No stakeholder sign-off may be interpreted as certification or regulatory approval.

## 8. Hypercare

Hypercare is a controlled post-go-live period with:

- daily safety, data and interface reconciliation;
- wrong-patient and medication-safety review;
- critical-result closure monitoring;
- interface backlog and replay review;
- login, kiosk, portal and appointment monitoring;
- clinical/nursing/pharmacy support shifts;
- training and super-user coverage;
- change freeze for noncritical enhancements;
- daily incident and defect triage;
- explicit exit criteria and ownership.

## 9. NFR and operating evidence

At release:

- availability target and monthly evidence;
- RTO/RPO and restore-test evidence;
- p95 chart read and clinical write latency;
- external interface availability;
- browser/device compatibility matrix;
- accessibility conformance report and VPAT/ACR planning;
- language/accessibility test evidence;
- audit completeness/tamper-gap evidence;
- capacity, load and surge results;
- key rotation/restore evidence;
- backup and isolated recovery evidence;
- PHI/redaction and log review.

Targets remain contractual and operational objectives, not guarantees or
compliance claims.

## 10. Phase 5 deliverables

- Integration partner inventory and conformance matrix
- Source-to-target mapping catalog
- Migration code, extraction manifests and transformation version
- Data-quality and reconciliation reports
- Clinical and technical UAT evidence
- Interface conformance and negative-test evidence
- Restore/rollback/downtime evidence
- Cutover runbook and stop criteria
- Production gate and sign-off record
- Hypercare plan and exit criteria
- Vendor exit and portability evidence
