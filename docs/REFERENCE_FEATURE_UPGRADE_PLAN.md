# Reference Feature Upgrade Plan

## 1. Which references are useful

### A. NursingFYI Drugs and Pharmacology

Use first as an implementation reference for:

- Drug monograph search and faceted filtering
- RxNorm/NDC/SNOMED/DEA/CPT-style code fields
- Admin-authored monograph revisions
- Import locking and stale-record soft deactivation
- High-alert, black-box and REMS flags
- Drug-learning quiz experiences
- Drug-drug, IV-compatibility and dose-range safety screens
- Monograph revision audit history
- DRIQ-style pre-administration rationale and eMAR workflows
- OpenFDA/PubChem retrieval with allowlisted destinations

Do not import the 440-row corpus or deterministic rule tables until:

- every source and license is identified;
- clinical and pharmacy review approves the content;
- RxNorm/NDC mappings are current;
- dose rules are jurisdiction/formulary-specific;
- provenance and source update dates are retained;
- deterministic results are separated from optional AI opinions;
- production data is not trained or represented as universally authoritative.

The 16-dose-rule, 19-interaction and 24-IV-pair examples are useful test vectors,
not a complete medication-safety engine.

### B. NursingFYI Virtual EHR

Use selected workflows for clinical education and a simulation environment:

- Fictional patient admission
- 7-step ADPIE progression
- 15-tab EMR-style chart
- Vital signs, MEWS and assessment flowsheets
- Nursing care plans with NANDA/NIC/NOC concepts
- SBAR handoff with chart-fact coverage
- eMAR and barcode practice
- DRIQ education gates
- Wound, I/O, lines, drains and education documentation
- Clinical deterioration drills
- Discharge planning
- Student debrief and mastery scoring

Do not expose these learning datasets to a real-patient production chart without:

- strict tenant and fictional-record isolation;
- explicit fictional/simulation labeling;
- separate user, encounter and content domains;
- removal or replacement of any hardcoded teaching rules;
- independent clinical validation;
- protection against accidental real-patient association.

### C. Medicinal Plants

Use only as a lower-risk educational/reference adjunct:

- Botanical monograph reference
- Integrative Healing Arts textbook catalog
- Herb and supplement search
- Plant family, system, constituent and safety fields
- Herb-drug interaction warning layer
- Educational plant-detail and table views
- Admin-controlled monograph revision history

Do not use it as a dosing engine or treatment recommendation service. Plant names,
species, preparations, concentrations and evidence quality vary widely. Contraindications,
interaction severity and lack-of-evidence must be explicit.

## 2. Recommended implementation priority

### Priority 1 — Medication reference

Implement:

1. Versioned medication monograph table.
2. RxNorm/NDC/DEA/SNOMED code fields.
3. Search, faceting and full-text/trigram search.
4. Admin authoring and revision audit.
5. Soft deactivation and import locking.
6. OpenFDA and PubChem retrieval as versioned external data.
7. High-alert/black-box/REMS display flags.

### Priority 2 — Medication safety

Implement only after a clinical formulary and review committee:

1. Drug-drug interaction service.
2. Drug-allergy cross-reactivity service.
3. Duplicate therapy checks.
4. Dose-range and unit checks.
5. Pediatric verified-weight checks.
6. IV compatibility matrix.
7. ESRD/renal, pregnancy and geriatric rules.
8. Hard-stop versus soft-alert override lineage.

The existing repository must remain the authority for safety checks. External monograph
text should not replace a licensed clinical decision-support service.

### Priority 3 — Virtual training EHR

Add a separate simulation tenant or feature mode:

1. Fictional patient PHI guard.
2. Scenario registry and versioning.
3. ADPIE state machine.
4. Scenario chart hydration.
5. Nursing assessment and care-plan workspaces.
6. eMAR, DRIQ and BCMA drills.
7. MEWS/deterioration rescue drills.
8. SBAR and clinical-debrief scoring.
9. Learner mastery and instructor feedback.
10. Separation from real patient data and real medication order APIs.

### Priority 4 — Botanical and integrative medicine

Implement as an information layer:

1. Plant monograph catalog.
2. Species and botanical synonym fields.
3. Preparation and route qualifiers.
4. Evidence grade and reference provenance.
5. Herb-drug interaction warnings.
6. Patient-facing plain-language cautions.
7. Explicit “not a treatment recommendation” notice.
8. No direct-prescribing workflow.

## 3. Upgrade method

Use the strangler pattern:

1. Add adapters for external drug, plant and simulation data.
2. Import source records into staging tables.
3. Normalize names and aliases.
4. Map to RxNorm, NDC, SNOMED, LOINC or botanical identifiers.
5. Preserve original source values and provenance.
6. Add effective-from/effective-to versions.
7. Require clinical approval before activation.
8. Add search, UI and API contracts.
9. Run safety and tenant-isolation tests.
10. Deploy one feature behind a feature flag.
11. Reconcile data and monitor safety-alert outcomes.
12. Remove or disable legacy/ad hoc rule sets.

Do not overwrite existing migration ordering. Add new migrations after
`014_governance_validation_nfr.sql`.

## 4. Suggested next migrations

### `015_drug_reference_catalog.sql`

Add or extend:

- Drug generic and brand names
- RxNorm CUI, NDC and SNOMED identifiers
- Therapeutic and pharmacologic classes
- Routes and dosage forms
- High-alert and black-box flags
- Contraindications and adverse effects
- Interactions and nursing guidance
- Source provenance and effective dates
- Locked fields and revision history
- Soft activation/deactivation

### `016_medication_safety_rules.sql`

Add:

- Rule release/version
- Rule type
- Severity and disposition
- Applicable population and formulary
- Evidence and limitations
- Override reason and actor
- Result and correlation ID
- Approved/active/retired status

### `017_virtual_hospital_simulation.sql`

Add:

- Fictional encounter mode
- Scenario catalog/version
- ADPIE state and transition history
- Learner/debrief records
- DRIQ/eMAR/BCMA drill outcomes
- Explicit real-patient isolation
- PHI certification and prohibited-content scan evidence

### `018_medicinal_plant_reference.sql`

Add:

- Botanical name and synonym
- Preparation and route
- Active constituents
- Evidence grade
- Herb-drug interaction release
- Contraindication and warning fields
- Source and reference provenance
- Soft activation/deactivation

## 5. Features that add the most value

Highest value and lowest clinical-risk order:

1. Drug monograph search and admin-governed revisions.
2. Pharmacology curriculum and quiz tools.
3. Fictional Virtual Hospital simulation.
4. MEWS, deterioration and SBAR educational workflows.
5. NANDA/NIC/NOC care-plan education.
6. Source-attributed medicinal-plant reference.
7. Herb-drug interaction screening with explicit uncertainty.
8. DRIQ/eMAR/BCMA training simulations.
9. Deterministic medication safety checks as a licensed/clinically approved module.
10. Optional AI second opinion for educational rationale only.

Do not start with an autonomous AI medication recommendation feature.

## 6. Features to avoid until separate review

- Autonomous medication prescribing or dose selection
- Real-time AI patient triage
- AI-only allergy or contraindication decisions
- Autonomous DRIQ override
- Ambient documentation as an authoritative clinical note
- Medicinal-plant treatment plans
- Direct e-prescribing based on scraped external labels
- Automatic medication, allergy or patient merge
- Real-patient mode inside the virtual-hospital environment

## 7. Testing and release gates

For drug and plant upgrades:

- license and source provenance review
- terminology license/version review
- pharmacy and informatics clinical sign-off
- drug-unit conversion tests
- interaction and allergy negative tests
- pediatric weight and route negative tests
- wrong-patient and wrong-medication tests
- source-import revision-lock tests
- stale/retired monograph tests
- external API failure and allowlist tests
- PHI-safe logging tests
- accessibility and mobile UI tests

For Virtual Hospital upgrades:

- fictional-PHI guard tests
- real-patient chart isolation tests
- scenario version and expected-outcome tests
- DRIQ hard-stop tests
- BCMA five-rights tests
- MEWS and deterioration threshold tests
- SBAR fact coverage tests
- AI and human-review separation tests

## 8. Regulatory and clinical boundaries

No imported reference data or implementation pattern should be represented as:

- FDA approval or cleared medical-device functionality
- a complete formulary or interaction database
- certification of therapeutic accuracy
- authorization to prescribe or administer
- substitute for patient-specific clinical judgment
- proof of HIPAA, GDPR, 42 CFR or ONC compliance

Every clinical feature needs an intended-use statement, human oversight,
feature-specific regulatory assessment, evidence grading and local governance.
