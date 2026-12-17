# Production EHR/EMR Design

Phased design and database foundation for a secure, interoperable, multi-facility
Electronic Health Record/Electronic Medical Record platform.

This repository currently provides architecture specifications and PostgreSQL
migrations/tests. It does not provide a complete clinical application and must not
be used for patient care until independent clinical, privacy, security, legal,
accessibility and operational review is complete.

## Status

The repository includes:

- Modular multi-tenant architecture and non-functional requirements
- Tenant and facility database isolation with PostgreSQL RLS
- Foundation identity, EMPI, audit and amendment concepts
- Clinical core, nursing/MAR and specialty foundations
- Scheduling, CPOE, diagnostics and referral workflows
- Transitions, RCM, patient portal and interoperability foundations
- Compliance, CDS/AI governance and safety-event structures
- Workforce, supply, analytics and quality foundations
- Downtime, offline reconciliation and data-lifecycle controls
- Change governance, validation evidence and production-gate models
- Migration and go-live planning

See [EHR_SYSTEM_DESIGN.md](docs/EHR_SYSTEM_DESIGN.md) for the complete design index.

## Key documentation

- [Architecture and system design](docs/EHR_SYSTEM_DESIGN.md)
- [Security and permissions implementation](docs/PHASE3_SECURITY_IMPLEMENTATION.md)
- [Module A: Foundation and identity](docs/PHASE4_MODULE_A_FOUNDATION.md)
- [Module B: Clinical core](docs/PHASE4_MODULE_B_CLINICAL_CORE.md)
- [Module C: Nursing and MAR](docs/PHASE4_MODULE_C_NURSING.md)
- [Module D: Specialty and ancillary](docs/PHASE4_MODULE_D_SPECIALTY.md)
- [Modules E/F: Scheduling and CPOE](docs/PHASE4_MODULE_EF_SCHEDULING_CPOE.md)
- [Modules G/H: Transitions and RCM](docs/PHASE4_MODULE_GH_TRANSITIONS_RCM.md)
- [Modules I/J: Portal and interoperability](docs/PHASE4_MODULE_IJ_PORTAL_INTEROP.md)
- [Modules K/L: Security and AI governance](docs/PHASE4_MODULE_KL_SECURITY_SAFETY_AI.md)
- [Modules M/N: Workforce and analytics](docs/PHASE4_MODULE_MN_WORKFORCE_ANALYTICS.md)
- [Modules O/P: Resilience and lifecycle](docs/PHASE4_MODULE_OP_RESILIENCE_LIFECYCLE.md)
- [Modules Q/R/S: Governance and validation](docs/PHASE4_MODULE_QRS_GOVERNANCE_VALIDATION.md)
- [Phase 5: Integration and go-live](docs/PHASE5_INTEGRATION_VALIDATION_GOLIVE.md)
- [Phase 6: Reference gap analysis](docs/PHASE6_REFERENCE_GAP.md)

## Database setup

Requirements:

- Docker with Docker Compose
- `make`

Start PostgreSQL:

```bash
make db-up
```

Run the SQL test suites:

```bash
make db-test
```

Reset the local database:

```bash
make db-reset
```

Stop the database:

```bash
make db-down
```

The migrations are in `database/migrations/`, and SQL test files are in
`database/tests/`.

## Safety and compliance boundaries

This project does not claim or imply:

- HIPAA, GDPR or 42 CFR compliance certification
- ONC certification or regulatory approval
- FDA clearance or exemption
- Clinical safety certification
- WCAG certification
- Payer or interoperability conformance certification

Actual production use requires:

- Clinical and nursing validation
- Pharmacy and medication-safety review
- HIM/records and privacy review
- Legal/compliance review
- Security testing and risk assessment
- Accessibility testing
- Interface conformance testing
- Migration reconciliation and cutover approval
- Backup, restore and disaster-recovery testing

## Repository scope

The public candidate-source gap analysis is not a source-code vulnerability review
and does not establish that any candidate EHR is suitable for reuse. Reuse and
migration require separate license review, source inspection and validation.
