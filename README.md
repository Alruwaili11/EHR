# Production EHR/EMR Design

Phased database and architecture foundation for a secure, interoperable,
multi-facility Electronic Health Record/Electronic Medical Record platform.

> **Status:** This repository is a design and SQL foundation, not a complete
> clinical application. It must not be used for patient care without clinical,
> nursing, pharmacy, privacy, security, legal, accessibility and operational
> validation.

## Contents

- [Project status](#project-status)
- [Architecture](#architecture)
- [Repository directory](#repository-directory)
- [Database migration guide](#database-migration-guide)
- [Database schema groups](#database-schema-groups)
- [Safety and security model](#safety-and-security-model)
- [Phase and module implementation](#phase-and-module-implementation)
- [Reference feature upgrades](#reference-feature-upgrades)
- [Database setup](#database-setup)
- [SQL test suites](#sql-test-suites)
- [Key documentation](#key-documentation)
- [Compliance and regulatory boundaries](#compliance-and-regulatory-boundaries)

## Project status

The repository includes:

- PostgreSQL foundation for tenants, facilities, principals and patients
- EMPI and reversible merge foundations
- RBAC/ABAC, break-glass, key-scope and append-only audit foundations
- Problems, allergies, medications, orders, observations and documents
- Clinical notes, immunizations, directives and CDS governance
- Full nursing assessment, MAR, risk, care-plan and handoff structures
- Emergency, perioperative, obstetric, pediatric, behavioral, dental and LTPAC models
- Scheduling, CPOE, specimens, critical results and referral closures
- Transitions, medication reconciliation, RCM and remittance structures
- Patient portal, SMART/FHIR, C-CDA and interface replay foundations
- Security incidents, breach review, 42 CFR Part 2 and AI governance
- Workforce, inventory, bed management, quality and analytics structures
- Downtime/offline reconciliation and retention/legal-hold controls
- Change control, training, cutover, requirement and NFR evidence
- Drug monographs, medication-safety rules and virtual-hospital simulation
- Medicinal-plant monographs and herb-drug interaction evidence
- NANDA-I/NIC/NOC taxonomy releases and care-plan drafts

No application server or browser frontend is implemented in this repository.
The deliverables are SQL schemas, SQL tests and architectural specifications.

## Architecture

```text
React/TypeScript clients
        |
WAF / API gateway / OIDC-SAML identity
        |
Java/Spring modular backend (planned)
        |
PostgreSQL + RLS + governed audit
        |
FHIR/C-CDA/HL7/Direct/XDS integration edge
        |
Object storage / durable broker / terminology services
        |
Governed de-identification and analytics plane
```

Core design principles:

- Tenant and facility isolation is mandatory.
- Tenant IDs are server-resolved, never client-authoritative.
- Signed clinical records retain immutable lineage.
- Corrections use addenda or entered-in-error history.
- Safety-critical actions require explicit audit and role/purpose context.
- Medication, patient identity and result workflows prioritize safety.
- Interoperability remains versioned and terminology-aware.
- Migrations are append-only and reconciliation-oriented.

## Repository directory

```text
.
├── README.md
├── Makefile
├── docker-compose.yml
├── database/
│   ├── migrations/
│   │   ├── 001_foundation.sql
│   │   ├── 002_clinical_foundation.sql
│   │   ├── 003_security_rbac.sql
│   │   ├── 004_foundation_identity_integrity.sql
│   │   ├── 005_clinical_core.sql
│   │   ├── 006_nursing_care_delivery.sql
│   │   ├── 007_specialty_ancillary.sql
│   │   ├── 008_scheduling_cpoe.sql
│   │   ├── 009_transitions_rcm.sql
│   │   ├── 010_portal_interop.sql
│   │   ├── 011_security_safety_governance.sql
│   │   ├── 012_workforce_analytics.sql
│   │   ├── 013_resilience_lifecycle.sql
│   │   ├── 014_governance_validation_nfr.sql
│   │   ├── 015_drug_reference_catalog.sql
│   │   ├── 016_medication_safety_rules.sql
│   │   ├── 017_virtual_hospital_simulation.sql
│   │   ├── 018_medicinal_plant_reference.sql
│   │   └── 019_nanda_nic_noc_catalog.sql
│   └── tests/
│       ├── 001_foundation_test.sql
│       ├── 002_clinical_foundation_test.sql
│       ├── 003_security_rbac_test.sql
│       ├── 004_foundation_identity_integrity_test.sql
│       ├── 005_clinical_core_test.sql
│       ├── 006_nursing_care_delivery_test.sql
│       ├── 007_specialty_ancillary_test.sql
│       ├── 008_scheduling_cpoe_test.sql
│       ├── 009_transitions_rcm_test.sql
│       ├── 010_portal_interop_test.sql
│       ├── 011_security_safety_governance_test.sql
│       ├── 012_workforce_analytics_test.sql
│       ├── 013_resilience_lifecycle_test.sql
│       ├── 014_governance_validation_nfr_test.sql
│       ├── 015_drug_reference_catalog_test.sql
│       ├── 016_medication_safety_rules_test.sql
│       ├── 017_virtual_hospital_simulation_test.sql
│       ├── 018_medicinal_plant_reference_test.sql
│       └── 019_nanda_nic_noc_catalog_test.sql
└── docs/
    ├── EHR_SYSTEM_DESIGN.md
    ├── PHASE3_SECURITY_IMPLEMENTATION.md
    ├── PHASE4_MODULE_A_FOUNDATION.md
    ├── PHASE4_MODULE_B_CLINICAL_CORE.md
    ├── PHASE4_MODULE_C_NURSING.md
    ├── PHASE4_MODULE_D_SPECIALTY.md
    ├── PHASE4_MODULE_EF_SCHEDULING_CPOE.md
    ├── PHASE4_MODULE_GH_TRANSITIONS_RCM.md
    ├── PHASE4_MODULE_IJ_PORTAL_INTEROP.md
    ├── PHASE4_MODULE_KL_SECURITY_SAFETY_AI.md
    ├── PHASE4_MODULE_MN_WORKFORCE_ANALYTICS.md
    ├── PHASE4_MODULE_OP_RESILIENCE_LIFECYCLE.md
    ├── PHASE4_MODULE_QRS_GOVERNANCE_VALIDATION.md
    ├── PHASE4_MODULE_DRUG_REFERENCE_CATALOG.md
    ├── PHASE4_MODULE_MEDICATION_SAFETY_RULES.md
    ├── PHASE4_MODULE_VIRTUAL_HOSPITAL_SIMULATION.md
    ├── PHASE4_MODULE_MEDICINAL_PLANT_REFERENCE.md
    ├── PHASE4_MODULE_NANDA_NIC_NOC_CATALOG.md
    ├── PHASE5_INTEGRATION_VALIDATION_GOLIVE.md
    ├── PHASE6_REFERENCE_GAP.md
    └── REFERENCE_FEATURE_UPGRADE_PLAN.md
```

## Database migration guide

Migrations are ordered and mounted by PostgreSQL Docker initialization. Do not
renumber or reorder existing migrations.

| Migration | Primary purpose |
|---|---|
| `001_foundation.sql` | Schema, tenants, facilities, principals, patients, identifiers, EMPI reviews/merges, audit |
| `002_clinical_foundation.sql` | Locations, providers, encounters, coverage, problems, allergies, medications, orders, observations, documents and consent |
| `003_security_rbac.sql` | Roles, permissions, sessions, break-glass, ABAC policy and key scopes |
| `004_foundation_identity_integrity.sql` | Demographic history, EMPI candidates, corrections, amendments, access requests and disclosure accounting |
| `005_clinical_core.sql` | Notes, templates, order sets, immunizations, directives, code status, safety checks and CDS decisions |
| `006_nursing_care_delivery.sql` | Assessments, risks, care plans, nursing notes, MAR, I/O, wounds, handoffs and discharge |
| `007_specialty_ancillary.sql` | ED, perioperative, obstetric, pediatric, behavioral, dental, LTPAC, telehealth and inventory |
| `008_scheduling_cpoe.sql` | Schedules, waitlists, queues, kiosk, specimens, critical results and referral loops |
| `009_transitions_rcm.sql` | Transitions, SDOH, outreach, eligibility, authorization, claims and payments |
| `010_portal_interop.sql` | Portal accounts/proxy/export, FHIR/SMART, C-CDA and exchange interface records |
| `011_security_safety_governance.sql` | Risk/vendor/access review, incidents, breaches, Part 2, EPCS, SAFER and AI governance |
| `012_workforce_analytics.sql` | Credentials, shifts, inventory, beds, quality measures, attribution and reports |
| `013_resilience_lifecycle.sql` | Downtime/offline, MDM, restore, retention, holds, purge and vendor export |
| `014_governance_validation_nfr.sql` | Change/release control, traceability, tests, NFRs, gates, reconciliation and hypercare |
| `015_drug_reference_catalog.sql` | Drug monographs, aliases, sources, imports, revisions and search |
| `016_medication_safety_rules.sql` | Medication-safety rule releases, evaluations, test vectors and overrides |
| `017_virtual_hospital_simulation.sql` | Fictional virtual encounters, ADPIE, SBAR, MAR, deterioration drills and debrief |
| `018_medicinal_plant_reference.sql` | Plant monographs, aliases, interactions, evidence releases and revisions |
| `019_nanda_nic_noc_catalog.sql` | NANDA-I/NIC/NOC releases, mappings and reviewed care-plan drafts |

For a new migration, use `020_*` or the next approved version. Preserve:

- Tenant composite keys and foreign keys
- `ehr.tenant_id` RLS context
- Optimistic version fields
- Idempotency keys for repeatable clinical/financial mutations
- Append-only audit or clinical history where required
- Effective-from/effective-to terminology and policy versions
- Provenance and source lineage

## Database schema groups

### Identity and record integrity

Primary tables include:

- `ehr.tenant`
- `ehr.facility`
- `ehr.location`
- `ehr.principal`
- `ehr.provider`
- `ehr.patient`
- `ehr.patient_name`
- `ehr.patient_identifier`
- `ehr.patient_contact`
- `ehr.patient_relationship`
- `ehr.patient_match_review`
- `ehr.empi_match_candidate`
- `ehr.patient_merge_event`
- `ehr.chart_correction_request`
- `ehr.record_amendment`
- `ehr.patient_access_request`
- `ehr.accounting_of_disclosure`

### Clinical foundation

Primary tables include:

- `ehr.appointment`
- `ehr.encounter`
- `ehr.coverage`
- `ehr.problem`
- `ehr.allergy_intolerance`
- `ehr.medication_statement`
- `ehr.medication_order`
- `ehr.medication_reconciliation`
- `ehr.service_request`
- `ehr.observation`
- `ehr.document`
- `ehr.consent`

### Clinical documentation and safety

Primary tables include:

- `ehr.clinical_note`
- `ehr.clinical_note_revision`
- `ehr.note_template`
- `ehr.order_set`
- `ehr.immunization`
- `ehr.advance_directive`
- `ehr.code_status`
- `ehr.medication_safety_check`
- `ehr.cds_decision`

### Nursing and care delivery

Primary tables include:

- `ehr.nursing_assessment`
- `ehr.risk_assessment`
- `ehr.care_plan`
- `ehr.nursing_note`
- `ehr.mar_administration`
- `ehr.intake_output`
- `ehr.nursing_weight`
- `ehr.wound_assessment`
- `ehr.nursing_handoff`
- `ehr.nursing_education_record`
- `ehr.nursing_discharge_plan`
- `ehr.nursing_task`
- `ehr.device_line`
- `ehr.isolation_precaution`
- `ehr.restraint_episode`

### Security and governance

Primary tables include:

- `ehr.role`
- `ehr.permission`
- `ehr.role_permission`
- `ehr.principal_role`
- `ehr.principal_facility_assignment`
- `ehr.abac_policy`
- `ehr.session`
- `ehr.break_glass_grant`
- `ehr.key_scope`
- `ehr.audit_event`
- `ehr.security_incident`
- `ehr.breach_assessment`
- `ehr.part2_segment`
- `ehr.epcs_event`
- `ehr.patient_safety_event`
- `ehr.root_cause_analysis`
- `ehr.cds_rule_release`
- `ehr.ai_model_release`
- `ehr.ai_generated_output`

### Terminology and reference content

Primary tables include:

- `ehr.terminology_system`
- `ehr.terminology_release`
- `ehr.terminology_concept`
- `ehr.terminology_mapping`
- `ehr.value_set`
- `ehr.value_set_member`
- `ehr.drug_monograph_source`
- `ehr.drug_monograph`
- `ehr.drug_monograph_revision`
- `ehr.drug_alias`
- `ehr.medicinal_plant_monograph`
- `ehr.medicinal_plant_alias`
- `ehr.herb_drug_interaction_release`
- `ehr.herb_drug_interaction`

## Safety and security model

### Multi-tenancy

- Every tenant-owned table has a `tenant_id`.
- Composite foreign keys prevent cross-tenant references.
- PostgreSQL RLS uses `ehr.tenant_id` transaction context.
- Application authorization must validate tenant, facility and purpose.
- Cross-tenant access requires a governed exchange relationship.

### Record integrity

- Signed records are retained and corrected through addenda/amendments.
- EMPI merges require review and independent approval in the target workflow.
- Emergency and offline records must reconcile before they become authoritative.
- MAR/barcode success does not prove medication administration.
- Closed critical results and submitted claims retain terminal immutability.

### Audit

The audit model records:

- Actor or service identity
- Tenant and facility
- Patient/resource reference
- Action, outcome and reason
- Purpose and policy version
- Correlation ID
- Source service and timestamp
- Prior and current event hashes

Audit metadata must exclude note bodies, identifiers, passwords and clinical payload.

### Encryption

The design uses:

- Managed KMS/HSM envelope encryption
- Tenant/environment/purpose key scopes
- Ciphertext format versioning
- Keyed HMAC for exact-match indexes
- Key rotation and restore testing
- Secrets outside source code and database

Implementation details remain deployment-specific and require key-management review.

## Phase and module implementation

See [EHR_SYSTEM_DESIGN.md](docs/EHR_SYSTEM_DESIGN.md) for the phase index.

The module groups are:

| Group | Area |
|---|---|
| A | Foundation, EMPI and record integrity |
| B | Clinical core |
| C | Nursing care delivery |
| D | Specialty and ancillary |
| E | Scheduling |
| F | CPOE and diagnostics |
| G | Transitions of care |
| H | Billing and revenue cycle |
| I | Patient portal |
| J | Interoperability |
| K | Security, privacy and compliance |
| L | Clinical safety and AI governance |
| M | Workforce and facilities |
| N | Analytics and quality |
| O | Resilience and mobile |
| P | Data lifecycle |
| Q | Governance |
| R | Validation |
| S | Non-functional requirements |
| T | Drug reference catalog |
| U | Medication-safety rules |
| V | Virtual hospital simulation |
| W | Medicinal-plant reference |
| X | NANDA/NIC/NOC care-plan catalog |

## Reference feature upgrades

The repository includes an upgrade plan for:

- Drug monograph search and governed revisions
- RxNorm/NDC/SNOMED-style reference fields
- Medication-safety rule releases and audited overrides
- Virtual-hospital fictional scenarios
- ADPIE, SBAR, eMAR/BCMA and deterioration training
- Medicinal-plant and herb-drug interaction references
- NANDA-I/NIC/NOC care-plan drafting and human review

The virtual-hospital and botanical modules are separated from real-patient operations.
Drug, dosing and interaction modules remain subject to licensed data, pharmacy
approval and jurisdiction-specific clinical validation.

See [REFERENCE_FEATURE_UPGRADE_PLAN.md](docs/REFERENCE_FEATURE_UPGRADE_PLAN.md).

## Database setup

Requirements:

- Docker with Docker Compose
- `make`
- PostgreSQL 16-compatible client behavior

Start PostgreSQL:

```bash
make db-up
```

Reset the local database:

```bash
make db-reset
```

Stop PostgreSQL:

```bash
make db-down
```

The local PostgreSQL configuration is defined in `docker-compose.yml`.
The local database credentials in this repository are development-only and must not
be reused in deployment.

## SQL test suites

Run all SQL test files:

```bash
make db-test
```

The test suite covers:

- Tenant/RLS isolation
- EMPI review and merge foundations
- Append-only audit and signed-record protection
- Nursing and MAR safety constraints
- Pediatric medication-weight constraints
- Critical-result and referral closure
- Portal/exchange immutable records
- Part 2 and clinically significant AI review
- Quality and report-access mutation
- Legal-hold purge blocking
- Production-gate immutability
- Drug catalog search/revision
- Medication-safety override
- Virtual-hospital FICT/terminal evidence
- Medicinal-plant revision
- NANDA/NIC/NOC search and reviewed care-plan draft

Test suites use rollback and negative constraints for safety scenarios. A passing
test must not be interpreted as clinical validation or regulatory conformance.

## Key documentation

- [Architecture and system design](docs/EHR_SYSTEM_DESIGN.md)
- [Security implementation](docs/PHASE3_SECURITY_IMPLEMENTATION.md)
- [Foundation module](docs/PHASE4_MODULE_A_FOUNDATION.md)
- [Clinical core](docs/PHASE4_MODULE_B_CLINICAL_CORE.md)
- [Nursing/MAR](docs/PHASE4_MODULE_C_NURSING.md)
- [Specialty modules](docs/PHASE4_MODULE_D_SPECIALTY.md)
- [Scheduling/CPOE](docs/PHASE4_MODULE_EF_SCHEDULING_CPOE.md)
- [Transitions/RCM](docs/PHASE4_MODULE_GH_TRANSITIONS_RCM.md)
- [Portal/interoperability](docs/PHASE4_MODULE_IJ_PORTAL_INTEROP.md)
- [Security/safety/AI](docs/PHASE4_MODULE_KL_SECURITY_SAFETY_AI.md)
- [Workforce/analytics](docs/PHASE4_MODULE_MN_WORKFORCE_ANALYTICS.md)
- [Resilience/lifecycle](docs/PHASE4_MODULE_OP_RESILIENCE_LIFECYCLE.md)
- [Governance/validation](docs/PHASE4_MODULE_QRS_GOVERNANCE_VALIDATION.md)
- [Drug reference catalog](docs/PHASE4_MODULE_DRUG_REFERENCE_CATALOG.md)
- [Medication-safety rules](docs/PHASE4_MODULE_MEDICATION_SAFETY_RULES.md)
- [Virtual-hospital simulation](docs/PHASE4_MODULE_VIRTUAL_HOSPITAL_SIMULATION.md)
- [Medicinal-plant reference](docs/PHASE4_MODULE_MEDICINAL_PLANT_REFERENCE.md)
- [NANDA/NIC/NOC catalog](docs/PHASE4_MODULE_NANDA_NIC_NOC_CATALOG.md)
- [Reference upgrade plan](docs/REFERENCE_FEATURE_UPGRADE_PLAN.md)
- [Phase 5 integration/go-live](docs/PHASE5_INTEGRATION_VALIDATION_GOLIVE.md)
- [Phase 6 reference gap](docs/PHASE6_REFERENCE_GAP.md)

## Compliance and regulatory boundaries

This repository does not claim or imply:

- HIPAA or GDPR compliance certification
- ONC health IT certification
- FDA clearance or exemption
- 42 CFR Part 2 compliance certification
- Clinical safety or medication-safety certification
- WCAG or accessibility certification
- Payer or interoperability conformance certification

Actual production use requires:

- Licensed terminology and drug/interaction data
- Clinical, nursing and pharmacy validation
- HIM/records and legal/privacy review
- Security engineering and penetration testing
- Accessibility and browser/device testing
- Interface conformance testing
- Semantic migration reconciliation
- Cutover, rollback and downtime drills
- Backup, restore and disaster-recovery testing
- Regulatory classification review for CDS and AI features

## Repository scope

The reference gap analysis assesses public candidate sources. It is not a source-code
vulnerability review or legal/licensing opinion. Reuse or migration requires
separate source inspection, license verification, security testing and clinical
validation.
