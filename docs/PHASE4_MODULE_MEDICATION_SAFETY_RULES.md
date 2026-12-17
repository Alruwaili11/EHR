# Phase 4 Medication Safety Rules

## Scope

This module provides governed medication-safety rule releases and append-only
evaluation/override evidence. It is not a complete drug-drug, dose-range or
IV-compatibility engine and must not be used for patient treatment without licensed
and clinically approved data and validation.

## Data model

- `ehr.medication_safety_rule_release`
- `ehr.medication_safety_evaluation`
- `ehr.medication_safety_override`
- `ehr.medication_safety_test_vector`

## API contracts

| Operation | Contract | Controls |
|---|---|---|
| Create rule release | `POST /v1/admin/medication-safety/rules` | Clinical/pharmacy approval |
| Activate rule | `POST /v1/admin/medication-safety/rules/{id}/activate` | Effective period and separation |
| Evaluate | `POST /v1/medication-safety/evaluate` | Tenant, patient, order, rule version |
| Override | `POST /v1/medication-safety/evaluations/{id}/override` | Alert status and reason |
| Cosign override | `POST /v1/medication-safety/overrides/{id}/cosign` | Supervision policy |
| Reverse override | `POST /v1/medication-safety/overrides/{id}/reverse` | Reason and actor |
| Test vector | `POST /v1/admin/medication-safety/test-vectors` | Evidence and expected result |

## Rule release

Each release includes:

- rule key and version
- rule type
- intended use
- source/evidence grade
- limitations and applicable scope
- severity and disposition
- effective period
- clinical/pharmacy ownership
- approval

Active rules must be effective-dated and tenant-approved. The target environment must
record the exact rule version used for every evaluation.

## Evaluation and override

- Evaluations retain patient, order, encounter, rule and correlation lineage.
- Input evidence and a hash of normalized rule input are retained.
- Hard-stops cannot be silently cancelled.
- Overrides require reason, category and actor.
- Hard-stop override requires clinical judgment or emergency category.
- Recorded overrides may require cosign by facility policy.
- Overrides are reversed with reason and actor, not silently changed.
- Evaluations and terminal overrides are append-only.

## Clinical-safety rules

- No rule is considered active without clinical and pharmacy approval.
- Hard-stop disposition is not inferred from a warning severity.
- Pediatric, renal and pregnancy logic requires approved patient context.
- Dosing rules require verified weight, unit and route.
- Interaction rules require versioned drug identifiers.
- A soft AI opinion never bypasses a deterministic hard-stop.
- Rule test vectors are regression evidence, not clinical validation by themselves.

## Test cases

Positive:

- Approve and activate a rule release
- Evaluate dose-range alert
- Record clinical-judgment override
- Create positive/negative/boundary test vectors
- Preserve rule and evaluation lineage

Negative:

- Evaluate with inactive or retired rule
- Override alert without reason or actor
- Hard-stop override with formulary-only category
- Cross-tenant rule or order
- Silently mutate evaluation
- Silently mutate recorded/reversed override
- Mix rule releases across repeated evaluations

Safety-critical:

- Wrong-patient medication evaluation
- Missing allergy or renal context
- Pediatric missing verified weight
- Hard-stop bypass
- Rule input ambiguity
- Unsupported NDC/RxNorm mapping
- AI-only warning represented as deterministic evidence

## Open risks

- Licensed interaction and dosing datasets require separate procurement and
  maintenance.
- Rule scope and test-vector coverage require pharmacy and clinical validation.
- Hard-stop and cosign behavior vary by facility and jurisdiction.
- EPCS and formulary systems require interface conformance.
- AI/CDS device-boundary assessment remains feature-specific.
