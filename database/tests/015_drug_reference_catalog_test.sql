\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-drug-reference', 'Drug Reference Tenant', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'drug-admin',
    'Drug Reference Admin', 'active'
)
RETURNING id AS principal_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.drug_monograph_source (
    tenant_id, source_name, source_type, source_url,
    license_terms, release_name, status, provenance
)
VALUES (
    :'tenant_id', 'Test Pharmacology Corpus', 'internal',
    'https://example.test/pharmacology',
    'Test-only; not a clinical source',
    'test-1', 'validated',
    '{"origin":"test-vector","reviewed":false}'
)
RETURNING id AS source_id \gset

INSERT INTO ehr.drug_monograph (
    tenant_id, slug, generic_name, brand_names, aliases,
    rxnorm_cui, therapeutic_class, pharmacologic_class,
    routes, is_active, is_high_alert, has_black_box_warning,
    requires_rems, contraindications, drug_interactions,
    dosing, nursing_assessment, administration,
    patient_education, source_id, search_text,
    source_kind, created_by
)
VALUES (
    :'tenant_id', 'furosemide', 'Furosemide',
    ARRAY['Lasix'], ARRAY['loop diuretic'],
    '460', 'Cardiovascular', 'Loop diuretic',
    ARRAY['PO', 'IV'], true, true, true, false,
    '[{"text":"Test contraindication"}]',
    '[{"text":"Test interaction"}]',
    '[{"route":"IV","testOnly":true}]',
    '[{"text":"Test nursing assessment"}]',
    '[{"text":"Test administration"}]',
    '[{"text":"Test patient education"}]',
    :'source_id',
    'Furosemide Lasix loop diuretic cardiovascular IV PO',
    'import', :'principal_id'
)
RETURNING id AS drug_id \gset

INSERT INTO ehr.drug_monograph_revision (
    tenant_id, drug_monograph_id, revision_number, action,
    before_data, after_data, changed_fields, note,
    actor_principal_id
)
VALUES (
    :'tenant_id', :'drug_id', 1, 'create',
    NULL,
    '{"genericName":"Furosemide"}',
    ARRAY['generic_name'], 'Test import',
    :'principal_id'
);

INSERT INTO ehr.drug_alias (
    tenant_id, drug_monograph_id, alias_type,
    alias_text, status, source_id
)
VALUES (
    :'tenant_id', :'drug_id', 'brand',
    'Lasix', 'active', :'source_id'
);

INSERT INTO ehr.drug_import_run (
    tenant_id, source_id, import_version, mode,
    status, source_hash, received_count, created_count,
    updated_count, deactivated_count, conflict_count,
    completed_at, started_by, result_summary
)
VALUES (
    :'tenant_id', :'source_id', 'test-1', 'incremental',
    'completed', decode(repeat('50', 32), 'hex'),
    1, 1, 0, 0, 0, now(), :'principal_id',
    '{"test":true}'
);

SELECT 1 / CASE
    WHEN EXISTS (
        SELECT 1
        FROM ehr.search_drug_monographs(
            :'tenant_id', 'Lasix', NULL, NULL, NULL, 20, 0
        )
        WHERE slug = 'furosemide'
    ) THEN 1
    ELSE 0
END;

\set ON_ERROR_STOP off
SAVEPOINT immutable_drug_revision;
UPDATE ehr.drug_monograph_revision
SET note = 'unauthorized mutation';
ROLLBACK TO SAVEPOINT immutable_drug_revision;
\set ON_ERROR_STOP on

ROLLBACK;
