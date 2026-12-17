# Phase 4 Medicinal Plant Reference

## Scope

This module provides botanical reference and herb-drug interaction evidence.
It does not provide prescribing, dosing or treatment authority.

## Data model

- `ehr.medicinal_plant_source`
- `ehr.medicinal_plant_monograph`
- `ehr.medicinal_plant_alias`
- `ehr.herb_drug_interaction_release`
- `ehr.herb_drug_interaction`
- `ehr.medicinal_plant_revision`

## API contracts

| Operation | Contract | Controls |
|---|---|---|
| Search | `GET /v1/medicinal-plants?q=&system=` | Tenant, active status, pagination |
| Detail | `GET /v1/medicinal-plants/{slug}` | Active or authorized admin view |
| Create | `POST /v1/admin/medicinal-plants` | Clinical review and source provenance |
| Update | `PATCH /v1/admin/medicinal-plants/{slug}` | Revision and field lock |
| Deactivate | `POST /v1/admin/medicinal-plants/{slug}/deactivate` | Soft deactivation |
| Revision history | `GET /v1/admin/medicinal-plants/{slug}/revisions` | Admin/auditor scope |
| Interaction release | `POST /v1/admin/herb-drug/releases` | Clinical approval |
| Interaction lookup | `GET /v1/herb-drug-interactions?plant=&drug=` | Effective release |

## Search behavior

Search supports:

- common name
- scientific name
- aliases and synonyms
- trigram similarity
- PostgreSQL full text
- body-system filters
- tenant isolation
- bounded pagination

## Clinical-safety rules

- Plant species and botanical preparation must be explicit.
- Interaction severity and evidence grade must be visible.
- Unknown evidence must not be presented as definite safety.
- Contraindication and warning fields require source provenance.
- Patient preparation, dose and route do not belong in this reference module.
- Herb-drug interactions require review against the patient's medication list.
- Plant monographs cannot be used for autonomous treatment or prescribing.

## Test cases

Positive:

- Create approved source
- Import botanical monograph
- Add common/scientific/synonym aliases
- Search by common/scientific name
- Filter by body system
- Create and activate herb-drug release
- Record possible/probable/major interaction
- Preserve revision history

Negative:

- Cross-tenant plant lookup
- Duplicate slug or alias
- Revision update/delete
- Interaction missing both plant and herb name
- Interaction missing both drug and drug-name
- Unreviewed release represented as active
- Missing evidence grade or source

Safety-critical:

- St. John's Wort and serotonergic or transplant medication interaction
- Warfarin and vitamin-K-rich herb evidence
- Pregnancy or pediatric safety omitted
- Toxic plant species conflated with a benign relative
- Concentrated extract dosage treated as an approved dose
- AI-extracted evidence presented without clinical review

## Open risks

- Botanical nomenclature varies across species and region.
- Preparation and concentration materially change risk.
- Evidence quality and interaction certainty differ widely.
- Product labeling and supplement contamination require separate data.
- Jurisdiction and payer rules may differ.
- Clinical and pharmacology review is mandatory before patient-facing use.
