# Phase 4 Drug Reference Catalog

## Scope

This module implements the first upgrade from the reference feature plan:
the drug monograph catalog and governed import/revision foundation. It does not
implement a complete medication interaction or dosing engine.

## Data model

- `ehr.drug_monograph_source`
- `ehr.drug_monograph`
- `ehr.drug_monograph_revision`
- `ehr.drug_import_run`
- `ehr.drug_monograph_import_item`
- `ehr.drug_alias`

## API contracts

| Operation | Contract | Controls |
|---|---|---|
| Search | `GET /v1/drug-monographs?q=&class=&route=&safety=` | Tenant, active-status, limit/offset |
| Detail | `GET /v1/drug-monographs/{slug}` | Active or authorized admin view |
| Create | `POST /v1/admin/drug-monographs` | Admin role, source provenance, review state |
| Update | `PATCH /v1/admin/drug-monographs/{slug}` | Field locking, revision, actor |
| Deactivate | `POST /v1/admin/drug-monographs/{slug}/deactivate` | Soft deactivation, revision |
| Import | `POST /v1/admin/drug-monographs/import` | Source hash, dry-run/force, reconciliation |
| History | `GET /v1/admin/drug-monographs/{slug}/revisions` | Admin/auditor scope |

## Search behavior

The PostgreSQL search function supports:

- exact and partial generic-name match
- brand and alias match
- trigram similarity
- PostgreSQL full-text match
- therapeutic class filter
- route filter
- high-alert, black-box and REMS filters
- tenant isolation
- bounded limit and offset

## Import governance

- Source is pinned to a release and effective period.
- Import records preserve source hash and source slug.
- Admin-owned fields are not silently overwritten.
- Import outcomes are recorded per item.
- Stale records are soft deactivated rather than deleted.
- Revision and import evidence is append-only.
- Conflicts and rejected values remain visible for reconciliation.

## Clinical-safety rules

- Search records are reference data, not a patient-specific recommendation.
- Dosing and interaction JSON requires licensed, reviewed data.
- Black-box, high-alert and REMS flags require source and effective release.
- RxNorm/NDC/SNOMED mappings must not be inferred silently.
- Drug monographs cannot be used for autonomous prescribing or dose selection.
- Patient-specific allergy, interaction and dose checks require separate governed
  medication-safety modules.

## Test cases

Positive:

- Create validated source and import
- Create/import active drug
- Create brand and abbreviation aliases
- Search by generic name, brand and alias
- Filter high-alert, route and therapeutic class
- Preserve revision history
- Reconcile an import run

Negative:

- Cross-tenant source or drug lookup
- Duplicate slug or alias
- Completed import missing source hash
- Revision update/delete
- Import item update/delete
- Unreviewed source used in a production safety rule
- Silent generic-to-NDC/RxNorm substitution

Safety-critical:

- Stale monograph remains inactive
- Wrong-patient medication never uses catalog-only data
- Pediatric/renal/pregnancy dosing not inferred from reference text
- External OpenFDA/PubChem value is not used without provenance
- AI-extracted interaction text cannot bypass clinical review

## Open risks

- Drug corpus licensing and redistribution require legal review.
- RxNorm, NDC, SNOMED and DEA content require current licensed sources.
- Text search does not establish clinical terminology equivalence.
- Interaction, dosing and IV-compatibility engines remain separate.
- Local formulary, jurisdiction and payer rules may differ.
