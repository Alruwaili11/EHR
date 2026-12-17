\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-medicinal-plants', 'Medicinal Plants Tenant', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'botanical-admin',
    'Botanical Reference Admin', 'active'
)
RETURNING id AS principal_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.medicinal_plant_source (
    tenant_id, source_name, source_type, source_url,
    license_terms, release_name, status, provenance
)
VALUES (
    :'tenant_id', 'Test Botanical Reference', 'peer-reviewed',
    'https://example.test/botanical',
    'Test-only; not a clinical recommendation',
    'test-1', 'validated',
    '{"origin":"test-vector","reviewed":false}'
)
RETURNING id AS source_id \gset

INSERT INTO ehr.medicinal_plant_monograph (
    tenant_id, slug, common_name, scientific_name, botanical_family,
    description, traditional_history, origin, growing_conditions,
    active_constituents, pharmacology, benefits, side_effects,
    contraindications, safety, systems, preparations,
    evidence_grade, source_id, source_files, search_text,
    is_active, source_kind, created_by
)
VALUES (
    :'tenant_id', 'st-johns-wort', 'St. John''s Wort',
    'Hypericum perforatum', 'Hypericaceae',
    'Test monograph', 'Test historical text',
    'Test origin', 'Test growing conditions',
    '[{"constituent":"hypericin"}]',
    '{"mechanism":"test-only"}',
    '[{"benefit":"test"}]',
    '[{"effect":"test"}]',
    '[{"contraindication":"test"}]',
    '{"warning":"test-only"}',
    ARRAY['Mental Health', 'Neurological'],
    ARRAY['capsule', 'extract'],
    'test-evidence', :'source_id',
    ARRAY['test-source'], 'St Johns Wort Hypericum perforatum',
    true, 'import', :'principal_id'
)
RETURNING id AS plant_id \gset

INSERT INTO ehr.medicinal_plant_alias (
    tenant_id, plant_monograph_id, alias_type,
    alias_text, status, source_id
)
VALUES (
    :'tenant_id', :'plant_id', 'scientific',
    'Hypericum perforatum', 'active', :'source_id'
);

INSERT INTO ehr.medicinal_plant_revision (
    tenant_id, plant_monograph_id, revision_number, action,
    before_data, after_data, changed_fields, note,
    actor_principal_id
)
VALUES (
    :'tenant_id', :'plant_id', 1, 'create',
    NULL,
    '{"commonName":"St. John''s Wort"}',
    ARRAY['common_name'], 'Test import',
    :'principal_id'
);

INSERT INTO ehr.herb_drug_interaction_release (
    tenant_id, release_name, release_version, status,
    effective_from, evidence_summary, limitations,
    approved_by, approved_at
)
VALUES (
    :'tenant_id', 'Test Herb-Drug Release', '1.0.0',
    'approved', now(),
    'Test interaction evidence',
    '[{"limitation":"not-clinical"}]',
    :'principal_id', now()
)
RETURNING id AS release_id \gset

INSERT INTO ehr.herb_drug_interaction (
    tenant_id, release_id, plant_monograph_id,
    herb_name, drug_name, interaction_severity,
    interaction_kind, evidence_grade, evidence_summary,
    clinical_effect, patient_caution, source_references,
    status
)
VALUES (
    :'tenant_id', :'release_id', :'plant_id',
    'St. John''s Wort', 'Test serotonergic drug',
    'possible', 'serotonergic', 'test-evidence',
    'Test evidence summary',
    'Test clinical effect',
    'Test patient caution',
    '[{"source":"test-only"}]', 'approved'
);

SELECT 1 / CASE
    WHEN EXISTS (
        SELECT 1
        FROM ehr.search_medicinal_plant_monographs(
            :'tenant_id', 'Hypericum', NULL, 20, 0
        )
        WHERE slug = 'st-johns-wort'
    ) THEN 1
    ELSE 0
END;

\set ON_ERROR_STOP off
SAVEPOINT immutable_plant_revision;
UPDATE ehr.medicinal_plant_revision
SET note = 'unauthorized mutation';
ROLLBACK TO SAVEPOINT immutable_plant_revision;
\set ON_ERROR_STOP on

ROLLBACK;
