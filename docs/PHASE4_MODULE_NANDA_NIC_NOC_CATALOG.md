# Phase 4 NANDA-I/NIC/NOC Catalog

## Scope

This module provides licensed taxonomy releases and care-plan drafts. It supports
clinical care planning and virtual-hospital education but does not claim that a
generated diagnosis or intervention is clinically appropriate for a patient.

## Data model

- `ehr.nursing_taxonomy_release`
- `ehr.nanda_diagnosis`
- `ehr.nic_intervention`
- `ehr.noc_outcome`
- `ehr.nanda_nic_noc_mapping`
- `ehr.care_plan_draft`

## API contracts

| Operation | Contract | Controls |
|---|---|---|
| Activate taxonomy | `POST /v1/admin/nursing-taxonomies` | Release/license/approval |
| Search NANDA | `GET /v1/nanda?q=` | Tenant and active release |
| Search NIC/NOC | `GET /v1/nic?q=` or `/v1/noc?q=` | Tenant and active release |
| Create mapping | `POST /v1/admin/nursing-taxonomies/mappings` | Evidence and approval |
| Generate draft | `POST /v1/care-plan-drafts` | Human review required |
| Review draft | `POST /v1/care-plan-drafts/{id}/review` | Clinician/instructor approval |

## Safety rules

- NANDA, NIC and NOC releases require explicit license, version and effective period.
- A generated PES statement is a draft, not an assessment conclusion.
- Patient-specific drafts require clinician review.
- Virtual-education drafts require instructor review.
- Diagnoses and interventions cannot be mapped solely by text similarity.
- Related factors, risk factors and defining characteristics must remain visible.
- Reviewed drafts are append-only and cannot be silently rewritten.

## Test cases

Positive:

- Activate NANDA-I, NIC and NOC releases
- Search a diagnosis
- Map diagnosis, intervention and outcome
- Generate virtual care-plan draft
- Review and accept a draft

Negative:

- Cross-tenant taxonomy lookup
- Duplicate taxonomy release
- Mapping missing diagnosis/intervention/outcome
- Clinical draft missing patient context
- AI-generated draft lacking human review
- Mutation of accepted/rejected draft

Safety-critical:

- Incorrect diagnosis inferred from incomplete assessment
- Intervention conflicting with allergies or order restrictions
- Outcome marked achieved without evidence
- Licensed taxonomy release reused outside its effective period

## Open risks

- NANDA-I, NIC and NOC use licensed terminology and require confirmed terms.
- Mapping evidence and local protocols require clinical governance.
- Text search is not a clinical diagnosis engine.
- Virtual drafts must remain isolated from real-patient care-plan records.
