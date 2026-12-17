# Phase 6 — Reference Gap Analysis

## Repository status

The in-repository reference build is not present. The current repository contains only
`README.md`. The following findings assess public source supplied by the requester.
They are evidence for a candidate-evaluation and migration strategy, not findings that
the repositories are certified or clinically validated.

## Candidate sources

| Source | Role in target | Verified evidence |
|---|---|---|
| OpenMRS Core | Candidate foundation and domain patterns | Patient/merge services, merge audit data, encounter, condition, allergy and medication-dispense movement |
| OHC CARE | Candidate modular EMR foundation | Django EMR models/viewsets for patient, identifier, allergy, encounter, consent, medication, referral and appointments |
| LibreHealth lh-ehr | Candidate legacy reference | Public repository is available, but source/version conformance was not assessed in this workspace |
| Infirmary Integrated | Training/simulation, not an EHR | Medical-device simulator |
| Project MONAI | Imaging AI component, not an EHR | Healthcare imaging toolkit |
| PsychoPy | Study/experiment tooling, not an EHR | Psychology and neuroscience experiment platform |
| openFDA | External regulatory-data source | Drug and device data source, not a patient record system |
| Health-Atlas | Reference source | Not assessed because source/design details were not provided |

## Public-source licensing

- OHC CARE: MIT.
- Infirmary Integrated: Apache-2.0.
- Project MONAI: Apache-2.0.
- PsychoPy: GPL-3.0.
- OpenMRS Core and LibreHealth: license metadata was not conclusively returned by GitHub
  API (`NOASSERTION`); counsel or the repository's license files must confirm terms before
  reuse.

Repository license discovery is not a legal opinion and does not replace dependency,
fork, distribution, patent, trademark, or clinical-regulatory review.

## OpenMRS evidence

OpenMRS exposes a `mergePatients(preferred, notPreferred)` service requiring edit-
patient privileges and serializes merge details through `PersonMergeLogData`.
The merge record includes moved encounters, conditions, allergies, medication
dispenses, orders, identifiers, addresses, names and prior demographic values.

### Strengths

- Existing patient/encounter/order/condition/allergy concepts.
- Explicit merge data structure and patient-merge privilege boundary.
- Tests exist for merge rollback, self-merge, and audit of moved observations.

### Gaps against the target

- Merge implementation is not by itself an EMPI: it does not define deterministic and
  probabilistic review thresholds, reversible merge workflow, or dual approval.
- `PersonMergeLogData` is a serialization/audit artifact, not evidence of a tenant-
  scoped, append-only, immutable patient-merge ledger.
- No public-source evidence inspected establishes tenant-wide RLS, break-glass,
  sensitive-record segmentation, field encryption, or audit-sink tamper evidence.
- The public-source license requires confirmation before reuse.

## OHC CARE evidence

CARE has Django EMR resources for:

- `Patient`, `PatientIdentifier`, `PatientOrganization`, and `PatientUser`.
- `AllergyIntolerance`.
- `Encounter`, `MedicationRequest`, `Consent`, `Referral`, `Appointment`, and
  `FileUpload`.
- Viewset authorization, encounter-based authorization, and organization/facility
  caches.

### Strengths

- Modular resource/viewset structure and encounter linkage.
- Existing consent and allergy resources.
- Appointment, medication, referral, laboratory, stock, and reporting-oriented modules.
- MIT license in repository metadata.

### Gaps against the target

- `Patient` stores addresses, phone numbers and identifiers in ordinary model fields;
  public-source evidence does not establish keyed HMAC lookup, field encryption,
  cross-facility identifier authorities, or identifier ciphertext separation.
- `PatientIdentifier.value` is a database field with a database index. It is not
  evidence of a blinded lookup or encrypted identifier design.
- `PatientOrganization` contains a TODO for role-based organization deny rules.
- Consent is a resource, but public-source evidence does not establish Part 2,
  psychotherapy-note segmentation, minor consent, revocation propagation to queued
  exports, or redisclosure enforcement.
- The allergy model includes status/category/criticality and encounter linkage, but
  public-source evidence does not establish dose-range/CDS checks, drug-drug checks,
  or verification workflow sufficient for administration safety.
- Public-source evidence does not establish a complete nursing assessment suite,
  nursing care plans, patient-specific MAR administration safety, or closed-loop
  handoff/discharge workflows.
- The source needs threat modeling and source-level authorization testing before any
  production treatment of the target's safety-critical modules.

## LibreHealth lh-ehr evidence

LibreHealth is a candidate legacy application but was not sufficiently inspected to
support a code-level gap verdict. Before migration:

- identify its license files and third-party dependencies;
- inventory schema, PHP/Python/Java modules, terminology, audit, authentication,
  authorization and interface code;
- determine whether it can be retained as a reference-only source or as a component;
- test all patient, medication, allergy, result and consent migration behavior.

No runtime or clinical feature should be migrated solely from repository descriptions.

## A–S risk summary

| Module | Status |
|---|---|
| A Identity/integrity | Partial; EMPI, consent segmentation and tamper-evident audit need new implementation |
| B Clinical core | Partial models exist; reconciliation, amendment, clinical signing and medication safety are unverified |
| C Nursing | No complete source-evidenced module; build a first-class workflow |
| D Specialty/ancillary | Some frontends/plugins exist; no source-evidenced complete safety variants |
| E Scheduling | Partial; add resource constraints, identity-safe check-in and waitlist rules |
| F CPOE/diagnostics | Partial lab/medication/referral concepts; add result reconciliation and critical-result closure |
| G Transitions | Build reconciliation, handoff and referral loop closure |
| H RCM | Billing/stock concepts exist; X12, claim scrubbing and remittance validation remain unverified |
| I Portal | Communications exist; build verified account, proxy, access-request and export controls |
| J Interoperability | SMART/FHIR and ABDM-related integrations exist in references; pin profiles and conformance test |
| K Security/privacy | Public evidence is insufficient; add policy engine, break-glass, audit sink and key management |
| L Safety/CDS/AI | Adjacent AI tools exist but are not clinical-governance implementations |
| M Workforce/facility | Partial facility/stock concepts; add credentialing, bed, maintenance and surge operations |
| N Analytics/quality | Reporting/cohort concepts exist; add measure governance and de-identification |
| O Resilience | No source-evidenced downtime/offline/DR implementation |
| P Lifecycle | No source-evidenced retention/hold/purge/export controls |
| Q Governance | Not established by source evidence |
| R Validation | Build safety regression and migration assurance |
| S NFR | Add and measure availability, RTO/RPO, latency, accessibility and residency |

## Recommended source strategy

Use OHC CARE or OpenMRS only as a design/migration reference unless a separate
security, licensing, clinical-safety, maintainability and conformance review passes.
Do not assume its Django or OpenMRS data model is secure or clinically complete.
For this repository, build the approved modular architecture and preserve compatibility
through adapters and migration tooling rather than copying unsafe concepts.

## Migration priority

1. Patient identifiers and EMPI: preserve source authority, source IDs, match/review
   outcomes, merge/unmerge history and reversible links.
2. Allergies, medication statements/orders, encounters and results: preserve source
   provenance and clinical status; validate medication safety before cutover.
3. Nursing/MAR, care plans, risks, handoffs and discharge planning.
4. Consent, proxies and sensitive-record policies.
5. Referrals, critical results, interface acknowledgments and reconciliation.
6. Billing, portal, analytics and specialty modules.

Every migration run must include semantic reconciliation and clinician signoff.
Row counts are insufficient.

## Refactor plan

Adopt a strangler pattern:

1. freeze candidate source-of-truth decisions;
2. add tenant/identity/provenance layers;
3. migrate immutable clinical facts with adapters;
4. run coexistence with explicit writer ownership;
5. route one facility/module at a time;
6. reconcile open safety work;
7. cut over only after all rollback and data-integrity gates pass.

## Production constraints

This gap analysis does not establish code vulnerability status, clinical safety,
licensing, certification or regulatory compliance. Any production use requires source
license review, security testing, clinical validation and legal/privacy approval.
