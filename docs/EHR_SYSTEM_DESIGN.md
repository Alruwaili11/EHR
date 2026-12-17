# Production EHR/EMR System — Comprehensive Design

> **Status:** Architectural and implementation specification. This document does not claim
> HIPAA, ONC, FDA, GDPR, or other certification or regulatory approval.

## Purpose

This document defines a secure, scalable, interoperable, multi-facility Electronic Health
Record/Electronic Medical Record platform. It is intended for clinical, legal, privacy,
security, accessibility, operations, and regulatory review before production use.

## Document index

| Section | Contents |
|---|---|
| [Phase 1](#phase-1--architecture-and-non-functional-requirements) | Assumptions, architecture, technology, tenancy and NFRs |
| [Phase 2](#phase-2--database-foundation) | Data model, EMPI and terminology strategy |
| [Phase 3](#phase-3--security-and-permissions) | RBAC/ABAC, audit, authentication, encryption |
| [Phase 4](#phase-4--clinical-and-operational-modules) | A–S module specifications |
| [Phase 5](#phase-5--validation-and-implementation-plan) | Integration, migration, validation and go-live |
| [Phase 6](#phase-6--reference-gap-analysis) | Candidate-source gap and refactor plan |

## Phase completion status

| Phase | Status | Required approval |
|---|---|---|
| 1. Architecture and NFRs | Specified | Architecture review |
| 2. Database and identity | Foundation migration drafted | Schema/data review |
| 3. Security and permissions | Specified | Privacy/security review |
| 4A. Foundation and identity integrity | Migration and test drafted | Clinical/privacy/security review |
| 4B. Clinical core | Migration and test drafted | Clinical safety/CDS review |
| 4C. Nursing care delivery | Migration and test drafted | Nursing safety/MAR review |
| 4D. Specialty and ancillary modules | Migration and test drafted | Specialty/Part 2/privacy review |
| 4E. Scheduling | Migration and test drafted | Scheduling/access review |
| 4F. CPOE and diagnostics | Migration and test drafted | Lab/radiology/closed-loop review |
| 4G. Transitions of care | Migration and test drafted | Clinical transition/SDOH review |
| 4H. Billing and revenue cycle | Migration and test drafted | Billing/payer/compliance review |
| 4I. Patient portal | Migration and test drafted | Patient access/privacy/accessibility review |
| 4J. Interoperability | Migration and test drafted | Standards/conformance/information-blocking review |
| 4K. Security, privacy and compliance operations | Migration and test drafted | Security/privacy/legal review |
| 4L. Clinical safety and AI governance | Migration and test drafted | Clinical safety/regulatory/AI review |
| 4M. Workforce, supply chain and facilities | Migration and test drafted | Workforce/operations/supply review |
| 4N. Analytics and quality | Migration and test drafted | Quality/privacy/statistics review |
| 4O. Resilience and mobile | Migration and test drafted | Operations/BCP/security review |
| 4P. Data lifecycle | Migration and test drafted | Records/legal/privacy review |
| 4Q. Implementation governance | Migration and test drafted | Governance/change-management review |
| 4R. Validation and testing | Migration and test drafted | Clinical/technical/validation review |
| 4S. Non-functional requirements | Migration and test drafted | Operations/security/accessibility review |
| 4T. Drug reference catalog | Migration and test implemented | Pharmacy/terminology/licensing review |
| 4U. Medication safety rules | Migration and test implemented | Pharmacy/clinical-safety/regulatory review |
| 4V. Virtual hospital simulation | Migration and test implemented | Nursing/clinical-safety/education review |
| 4W. Medicinal plant reference | Migration and test implemented | Botanical/pharmacy/privacy/licensing review |
| 4X. NANDA/NIC/NOC catalog | Migration and test implemented | Nursing/taxonomy/licensing review |
| 5. Validation and go-live | Integration/migration/go-live plan specified | Cutover/go-live governance |
| 6. Reference gap analysis | Preliminary public-source assessment | Source/build/code review |

## Scope assumptions

- Primary target: US acute-care and ambulatory facilities.
- Secondary targets: behavioral health, dentistry, pediatrics, obstetrics, LTPAC,
  perioperative care, telehealth, home health, hospice and rehabilitation.
- Federal requirements are a baseline. State, country, payer, facility, professional
  license, retention, consent and payer rules must be configured and independently
  reviewed.
- Clinical safety, patient matching, medication safety and auditability take priority
  over feature breadth.
- Multi-tenancy is facility-aware. A tenant is an independently governed legal
  organization. A facility is a child operating context within a tenant.
- Workloads begin in a modular monolith with strict domain boundaries and move to
  services only when measured isolation or scaling requirements justify it.

# Phase 1 — Architecture and non-functional requirements

## System architecture

```text
Clinicians / staff / patients / caregivers / external systems
                             |
              React TypeScript clients and mobile apps
                             |
 WAF + API gateway + OIDC/SAML identity provider + MFA
                             |
 Java 21 / Spring Boot modular monolith
 | Identity | EMPI | Consents | Encounters | Orders |
 | Nursing  | CDS    | Scheduling | RCM | Analytics |
                             |
        |                |                 |
 PostgreSQL         FHIR R4 API       Integration edge
 tenant RLS         US Core profile   HL7 v2 / C-CDA /
 and audit          SMART on FHIR     Direct / XDS / ABDM
        |                |                 |
 Transactional      Terminology       Durable queue + DLQ
 outbox / broker    and value sets    retry / replay
        |
 Object storage for documents, images and EDI artifacts
        |
 Governed analytics and de-identification plane

Cross-cutting:
- KMS/HSM envelope encryption
- Key and secrets management
- Central policy engine
- Break-glass
- Audit and immutable sink
- SIEM / OpenTelemetry
- Backup / restore / isolated recovery
- Redaction and PHI-safe telemetry
```

## Technology choices

| Area | Proposed choice |
|---|---|
| Frontend | React, TypeScript, accessible component system |
| Backend | Java 21, Spring Boot, strict module boundaries |
| Database | PostgreSQL with row-level security |
| Queue | Durable broker with transactional outbox |
| Object storage | Separate clinical metadata and malware-scanned content |
| Terminology | Versioned canonical terminology service |
| Interoperability | FHIR R4, SMART on FHIR, HL7 v2, C-CDA, Direct/XDS |
| Identity | OIDC and SAML federation through an approved identity provider |
| Observability | OpenTelemetry, metrics, logs, traces and SIEM |
| Security | Managed KMS/HSM, TLS, envelope encryption, managed secrets |

## Multi-tenancy

- Tenant ID is resolved from validated identity/session context.
- The tenant ID is never accepted as a client-controlled database authority.
- The application sets transaction-local tenant context after authorization.
- Every tenant-owned table has composite tenant keys and RLS.
- Facility authorization is layered on tenant isolation.
- Cross-tenant access is disabled unless a governed exchange relationship exists.
- Dedicated database, key and deployment isolation may be offered for residency or
  contractual requirements.
- UTC is used for storage. Source timezone and display timezone are retained.
- Terminology, language, units, legal record policy and consent semantics are
  effective-dated and configurable.

## Non-functional requirements

| Area | Proposed target |
|---|---|
| Availability | 99.95% monthly for core clinical read/write services |
| RTO | 4 hours for core records |
| RPO | 5 minutes for core transactional data |
| Recovery mode | Read-only recovery target within 15 minutes |
| Chart read/search | p95 2 seconds or less under agreed load |
| Clinical write | p95 1 second or less under agreed load |
| Encryption | TLS 1.2+ in transit; envelope encryption at rest |
| Audit | Complete, append-only, tamper-evident event chain |
| Browser support | Current and previous major Chrome, Edge, Firefox and Safari |
| Accessibility | WCAG 2.1 AA release target |
| API compatibility | Semantic API versions and migration policy |
| Residency | Default US region only after legal/data-residency review |

RTO/RPO, availability and latency are contractual targets only after measurement and
acceptance. External interface availability must be measured separately from the core.

## Regulatory assumptions

At the time of design:

- ONC HTI-1 adopted USCDI v3 as a baseline for the certification program beginning
  January 1, 2026.
- ONC HTI-2 2026 provisions include TEFCA and related information-sharing updates.
- FHIR R4 and US Core are the initial US exchange baseline.
- HHS stated the 2024 42 CFR Part 2 final rule compliance date is February 16, 2026.
- CMS-0057-F provisions have payer-type-specific and staged implementation dates.

The official rules must be checked before implementation or release. Jurisdiction,
state, payer and facility-specific requirements may differ.

# Phase 2 — Database foundation

## Core entities

Minimum core tables:

- Tenant
- Facility
- Location
- Principal
- Provider
- Patient
- Patient Name
- Patient Identifier
- Patient Contact
- Patient Relationship
- Patient Match Review
- Patient Merge Event
- Appointment
- Encounter
- Terminology System
- Terminology Release
- Terminology Concept
- Terminology Mapping
- Value Set
- Coverage
- Problem
- Allergy Intolerance
- Medication Order
- Medication Statement
- Medication Reconciliation
- Service Request
- Observation
- Document
- Consent
- Audit Event

## Identity strategy

### Patient identifiers

- MRNs are local to an assigning authority/facility.
- Source identifiers are preserved rather than overwritten.
- Identifier values are encrypted.
- Exact-match lookups use KMS-backed keyed HMAC blind indexes.
- SSN is never the universal patient key.

### EMPI

- Trusted identifier plus issuer is high-confidence deterministic evidence.
- Probabilistic matching uses normalized demographic and identifier evidence.
- Every match decision has a model/algorithm version and rationale codes.
- Low-confidence/conflicting candidates enter human review.
- Twins, household members and shared contacts require safeguards.
- Automatic merge is never based on a score alone.
- Merge/unmerge is dual-approved, reversible and fully audited.
- No destructive patient deletion is permitted.

### Terminology

- Store canonical system URI, release, code, display and source provenance.
- Pin ICD-10-CM/PCS, CPT, SNOMED CT, LOINC, RxNorm, NDC, UDI and UCUM releases.
- CPT and other proprietary terminology requires licensed use.
- Preserve historical code meaning across terminology updates.
- Mappings contain equivalence, valid periods and provenance.
- Do not silently substitute a code or unit during migration.

## Referential integrity

- Use UUID IDs and tenant-composite foreign keys.
- Apply RLS to every tenant-owned table.
- Use optimistic concurrency and idempotency keys for clinical mutations.
- Use append-only signed clinical and audit history.
- Amend or addendum rather than silently overwriting signed records.

## Schema location

The first foundation migration is stored in:

- `database/migrations/001_foundation.sql`
- `database/tests/001_foundation_test.sql`
- `docker-compose.yml`
- `Makefile`

# Phase 3 — Security and permissions

## RBAC roles

- Patient
- Caregiver/proxy
- Nurse
- Charge nurse
- Provider
- Specialist
- Resident/trainee
- Administrator
- Billing
- Laboratory
- Pharmacy
- Auditor
- Privacy officer
- Security officer
- Interface/service account

## ABAC inputs

- Tenant and facility
- Facility/unit assignment
- Patient care relationship
- Encounter state
- Role and credential
- Privileges and supervision
- Purpose of use
- Consent and sensitive-data category
- Patient age/capacity
- Session assurance and MFA
- Device risk
- Time and location
- Emergency/break-glass context
- Record/field classification

Deny by default when identity, tenant, purpose, consent or policy cannot be established.

## Permission principles

- Trainees cannot sign controlled documentation without supervisor cosign.
- Proxy access is an independent relationship with scope and expiry.
- Administrative users do not receive clinical chart access by role alone.
- Service accounts have resource and endpoint allowlists.
- Bulk export and print require separate authorization.
- Break-glass is patient-specific, short-lived and reviewed.
- Break-glass never bypasses a legal prohibition or invalid Part 2 restriction.
- Merge and key/role-policy changes require separation of duties.

## Authentication

- OIDC/OAuth 2.0 and SAML federation.
- Trusted issuer, audience, signature, algorithm and expiry validation.
- MFA for workforce and high-risk actions.
- Short-lived access tokens and revocable sessions.
- Secure cookie/session or bearer-token pattern, not both with conflicting controls.
- CSRF protection for browser session authentication.
- Account recovery, credential-stuffing protection and rate limits.
- Expiring privileged elevation and service-account credentials.

## Audit events

Audit at least:

- Login, logout, MFA, session, recovery and service-account use
- Patient search and chart view
- Create, edit, amend, addendum and entered-in-error
- Print, export and download
- Merge/unmerge and identity changes
- Consent and proxy changes
- Medication, allergy, order and result actions
- Critical-result notification and acknowledgment
- Break-glass use and review
- Role, policy, key, retention and configuration changes
- Interface receive/replay and report access

Audit event fields:

- Immutable event ID
- Tenant/facility
- Actor or service identity
- Patient/resource reference
- Action/outcome/reason
- Purpose and policy version
- Correlation ID
- Source service
- Timestamp
- Prior event hash and event hash
- Minimal metadata only

Never place passwords, tokens, note bodies, identifiers or raw clinical payloads in
application logs or audit metadata.

## Encryption

- Use managed KMS/HSM envelope encryption.
- Separate environment and tenant key scopes.
- Bind tenant, record, field and purpose to ciphertext context.
- Rotate KEKs and rewrap DEKs.
- Version ciphertext formats.
- Test key recovery and restore.
- Use keyed HMAC for necessary exact-match indexes.
- Keep secrets outside source and database.

# Phase 4 — Clinical and operational modules

## Phase 4 deliverable standard

Every module implemented from this specification must include and version:

1. Data model and migration plan.
2. API endpoints or service contracts.
3. UI screens and component hierarchy.
4. RBAC/ABAC permission matrix.
5. Audit event catalog.
6. Validation and clinical-safety rules.
7. Positive, negative and safety-critical test cases.
8. Open risks, assumptions and regulatory review items.

No module is complete until its requirement traceability, test evidence, clinical
sign-off, privacy/security review and rollback behavior are recorded.

## A. Foundation, identity and record integrity

### Data model

Patient, names, contacts, identifiers, relationships, match reviews, merge events,
demographic history, source links and review tasks.

### API contracts

- Patient search
- Patient create
- Demographic update
- Match review decision
- Merge proposal
- Independent merge approval
- Merge execution
- Merge reversal

### UI

- Registration
- Masked candidate comparison
- Duplicate review queue
- Merge governance
- Identity review and audit trail

### Safety rules

- Two identifiers before a high-risk chart association.
- Human review for low confidence/conflicting match.
- Dual independent approval for merge.
- Emergency registration is provisional and reconciled.
- Never merge based on name or address alone.

### Tests

- Twins/shared address
- Cross-tenant lookup
- Self-approval
- Stale merge
- Reversal
- Failed audit write
- Wrong-patient prevention

## B. Clinical core

Entities include clinical notes, revisions, attestation, problem/diagnosis, allergies,
medication statements/orders/reconciliation, immunizations, templates, order sets,
advance directives and code status.

Signed notes are immutable. Amendments add addenda or entered-in-error links. Medication
orders carry dose basis, unit, route, timing, indication and pharmacy lifecycle.

Safety requirements:

- No unit or route default for pediatric or high-alert medications.
- RxNorm/NDC and allergy/interaction/duplicate checks.
- Pediatric dosing uses verified weight and approved rules.
- Critical and amended results retain original and lineage.
- Copy-forward and copy-paste are visible and audited.
- Templates and order sets require versioned clinical approval.

## C. Nursing care delivery

Entities:

- Nursing assessment
- Risk assessment
- Care plan
- Nursing note
- MAR
- MAR administration
- PRN effectiveness
- Intake/output
- Weight measurement
- Wound assessment
- Handoff
- Education record
- Discharge plan
- Nursing task
- Device/line
- Isolation precaution
- Restraint episode

Required workflows:

- Admission and shift assessments
- Body-system and reassessment schedules
- Pain and risk instruments
- NEWS/MEWS-style escalation
- I/O, fluid balance and daily weight
- Barcode-assisted MAR and five-rights support
- Held/refused/missed/late doses
- SBAR handoff and readback
- Care plan goals, interventions and evaluation
- Shift census, acuity and workload
- Wounds, drains, ostomy and device lines
- Infection control, restraints and patient education
- Discharge planning and referrals

No barcode success is proof of administration. Each dose outcome is explicit and
immutable, with correction lineage.

## D. Specialty and ancillary modules

### Emergency Department

Triage, acuity, tracking board, reassessment, dispositions and departure. Unknown
patients use controlled provisional identity.

### Perioperative

Pre-op, intra-op, anesthesia, surgical checklist, PACU, implants, specimens, UDI,
handoff and operative note.

### Obstetrics

Pregnancy episodes, fetal assessments, labor events, delivery, newborn link,
postpartum risk and maternal-infant handoff.

### Pediatrics

Growth charts, percentile/z-score provenance, guardian authority, weight-based dose
checks and minor confidentiality.

### Behavioral health

DAP/BIRP/GIRP notes, psychotherapy segmentation, group sessions, screening,
care coordination and Part 2 consent/redisclosure controls.

### Dental

Anatomy model, odontogram, periodontal charting, dental findings, images,
treatment planning and procedure-based treatment.

### LTPAC

MDS, OASIS-style, hospice, inpatient rehab and PACIO-style transition. Assessment
instruments and submission formats must be effective-dated and approved.

### Other

Secure telehealth, secure messaging, eFax, CDS, quality analytics and clinical inventory.

## E. Scheduling

- Calendar and provider/room/resource schedules
- Booking, rescheduling and recurring appointments
- Waitlists and overbooking policy
- Kiosk check-in
- Queue and clinic status
- Reminders and no-show management
- DST/timezone-safe slots
- Kiosk identity verification

## F. CPOE and diagnostics

- Lab, imaging and referral orders
- Order sets and protocols
- Specimen collection and chain of custody
- Result import and reconciliation
- Critical-result notification
- Closed-loop acknowledgment and escalation
- Referral loop closure

## G. Transitions of care

- Admission, transfer and discharge
- Medication reconciliation
- Order reconciliation
- Discharge summary and medication list
- Referral loop closure
- Care-management registry
- SDOH screening
- Interpreter services
- RPM and patient-generated data
- Post-discharge outreach

## H. Billing and revenue cycle

- Eligibility 270/271
- Prior authorization
- Charge capture and coding
- Claim scrubbing
- CMS-1500/837
- 835 remittance
- EOB and denial management
- Appeals
- Payer contracts and fee schedules
- Patient estimates and payments
- Financial assistance and payment plans

## I. Patient portal

- Record access and export
- Appointments and check-in
- Secure messages
- Refill requests
- Consent and communication preferences
- Proxy/caregiver access
- Language/accessibility support
- Correction and access requests

## J. Interoperability

- FHIR R4 and SMART on FHIR
- US Core and USCDI-pinned profiles
- C-CDA generation and validation
- HL7 v2
- Direct/HIE/XDS
- Terminology server
- Lab, radiology, pharmacy, immunization and public-health interfaces
- Queue monitoring, replay and reconciliation
- Information-blocking exception documentation

## K. Security, privacy and compliance operations

- Risk analysis and control evidence
- BAA/DPA/vendor review
- Minimum necessary access
- Break-glass
- Field and transport encryption
- Key rotation and restore testing
- Access review and recertification
- Incident response and breach workflow
- 42 CFR Part 2 segmentation
- EPCS controls
- WCAG 2.1 AA
- Penetration and security test plan

## L. Clinical safety and AI governance

- Safety event reporting
- Near-miss and RCA workflows
- CDS rule versioning and approval
- Alert fatigue and override metrics
- SAFER Guide mapping
- AI/model/prompt versioning
- PHI redaction before model calls
- Human review of AI output
- Bias, omission and hallucination evaluation
- FDA device-boundary analysis per feature

## M. Workforce, supply chain and facilities

- Credentialing and privileging
- Licensure/expiration tracking
- Staff scheduling and fatigue rules
- Competency/training records
- On-call roster
- Item master and lot/expiry
- Recall, UDI, preference cards and case carts
- Equipment maintenance
- Bed management and surge capacity
- Emergency registration

## N. Analytics and quality

- Clinical and operational dashboards
- eCQM/MIPS workflows
- Attribution and risk stratification
- Gap-in-care outreach
- Payer and shared-savings analytics
- De-identification and re-identification controls
- Report access and export auditing

## O. Resilience and mobile

- Planned outage and read-only mode
- Downtime forms and reconciliation
- Isolated recovery environment
- Offline read-only and controlled offline documentation
- Sync and clinical conflict handling
- MDM/BYOD and remote wipe
- Downtime drills
- BCP and emergency preparedness

## P. Data lifecycle

- Retention by record type and jurisdiction
- Archive and legal hold
- Controlled purge
- De-identification and re-identification
- Data quality monitoring
- Master data management
- Vendor exit and portability
- Backup, restore and deletion evidence

# Phase 5 — Validation and implementation plan

## Implementation sequence

1. Foundation and tenant isolation
2. Identity, EMPI and audit
3. Patients, encounters and clinical records
4. Medication/allergy/result safety
5. Nursing, MAR and care plans
6. Scheduling and CPOE
7. Interoperability and interface operations
8. Clinical safety and governance
9. Portal and patient access
10. RCM and analytics
11. Specialty modules
12. Downtime and mobile
13. Migration and cutover
14. Hypercare and optimization

## Migration plan

1. Discover source schema, workflows, integrations and data ownership.
2. Profile duplicates, invalid identifiers, units/codes and provenance.
3. Define source-to-target mappings and versioned terminology.
4. Generate a controlled, repeatable, reversible ETL.
5. Rehearse repeated full-volume and delta migrations.
6. Reconcile patient, encounter, medication, allergy, result, document and consent
   semantics.
7. Define coexistence source-of-truth and interface routing.
8. Cut over per facility/module with stop criteria.
9. Preserve and reconcile writes made during coexistence.
10. Perform clinical, data, operational and technical hypercare.

## Required test areas

- Tenant and RLS isolation
- Wrong-patient prevention
- EMPI duplicates and merge/unmerge
- Medication/allergy/dose
- MAR and critical results
- Consent and proxy
- Sign/cosign/addendum
- Interface malformed/duplicate/out-of-order/replay
- Offline conflicts
- Backup restore
- Key rotation
- Audit tamper/gap
- Accessibility
- Load and surge
- Migration semantic reconciliation
- Browser/device matrix

## Production gates

No production use until approval by:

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
- Payer and partner owners

# Phase 6 — Reference gap analysis

## Public-source findings

### OpenMRS

OpenMRS Core contains patient, encounter, condition, allergy, order and medication
dispense concepts plus a patient merge service and merge serialization.

Gaps:

- EMPI thresholds and human review are not a complete EMPI implementation.
- Merge serialization is not evidence of dual approval, reversibility or tenant isolation.
- Sensitive-record segmentation and break-glass require verification.
- Encryption, audit sink and PHI-redaction controls require verification.
- License files must be confirmed before reuse.

### OHC CARE

CARE contains Django models/viewsets for patients, identifiers, allergies, encounters,
medications, consents, appointments, referrals and FHIR-like resources.

Gaps:

- PatientIdentifier stores a database-string value and public evidence does not establish
  encrypted/HMAC identifiers.
- Organization permission TODOs require a complete policy implementation.
- Consent behavior does not establish 42 CFR Part 2 or minor/proxy segmentation.
- Allergy and medication models do not establish full CDS/MAR safety.
- Complete nursing, care plans, handoffs and discharge workflows remain unverified.

### LibreHealth lh-ehr

LibreHealth is a legacy candidate reference but requires source, license and data-model
inspection before reuse or migration.

### Adjacent projects

- Infirmary Integrated: medical-device training simulator.
- Project MONAI: imaging AI toolkit.
- PsychoPy: psychology/neuroscience experiment platform.
- openFDA: regulatory drug/device data source.
- Health-Atlas: reference source not assessed here.

These projects are not automatically EHR foundations.

## Module A–S gap summary

| Group | Finding |
|---|---|
| A Foundation | Partial identity/patient concepts; EMPI and RLS not complete |
| B Clinical core | Partial clinical concepts; medication reconciliation and signed lineage need implementation |
| C Nursing | No complete source-evidenced nursing/MAR suite |
| D Specialty | Some plugins/tools exist; most specialty safety modules need implementation |
| E Scheduling | Partial appointments/queues; constraints and identity check-in need implementation |
| F CPOE | Partial orders/labs/referrals; critical-result closed loop remains unverified |
| G Transitions | Reconciliation, referrals and RPM need implementation |
| H RCM | Billing concepts exist; X12/835/appeal workflows remain unverified |
| I Portal | Patient communications exist; access/export/proxy controls need implementation |
| J Interoperability | SMART/FHIR/ABDM-related implementations exist; conformance not established |
| K Security | Tenant isolation, break-glass, key lifecycle and tamper-evident audit need implementation |
| L Safety/CDS | Adjacent AI exists; clinical governance and validation need implementation |
| M Operations | Facility/stock concepts exist; credentialing/bed/surge/maintenance need implementation |
| N Analytics | Reporting/cohort concepts exist; governed quality measures need implementation |
| O Resilience | No source-evidenced complete downtime/offline/DR implementation |
| P Lifecycle | Retention, holds, purge and portable exports need implementation |
| Q Governance | Not established by public repository descriptions |
| R Validation | Clinical, safety and migration evidence must be created |
| S NFR | Targets must be measured and signed off |

## Highest-priority production risks

- Wrong-patient merge and attachment
- Medication allergy, dose and MAR safety
- Critical-result routing and closure
- Consent/restriction/Part 2 enforcement
- Tenant/facility authorization
- Audit completeness and tamper evidence
- Interface retry/replay correctness
- Data migration provenance
- Offline/downtime reconciliation
- PHI leakage in logs and telemetry

## Refactor strategy

Adopt a strangler migration:

1. Retain existing systems behind adapters.
2. Establish tenant, identity and audit first.
3. Reconcile and migrate patient/clinical facts.
4. Add safety-critical nursing/MAR/ordering controls.
5. Enable controlled coexistence.
6. Route facilities/modules incrementally.
7. Cut over after complete reconciliation and rollback testing.

No source code was changed by this gap analysis. A source-specific implementation
requires an authorized checkout and license, build and test environment.

# Appendix — Clinical safety red lines

- Never silently merge patients.
- Never silently overwrite signed clinical records.
- Never infer no allergy when allergy status is unknown.
- Never infer normal vitals/results over missing or stale data.
- Never treat “sent” as “received”, “acknowledged” or “closed”.
- Never treat barcode success as medication administration.
- Never auto-apply a CDS/AI recommendation.
- Never expose restricted records in logs, analytics or telemetry.
- Never mark offline/downtime data authoritative before reconciliation.
- Never claim certification or regulatory approval.

# Appendix — Required professional review

Before production use, obtain documented review and sign-off from:

- Clinicians and clinical informatics
- Nursing and pharmacy
- Patient safety and quality
- HIM/records
- Privacy counsel
- Security engineering
- Regulatory/compliance counsel
- Accessibility experts
- Payer/interoperability partners
- Infrastructure and operations
- Data governance
- Independent clinical and security validation teams
