\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-nanda-nic-noc', 'NANDA NIC NOC Tenant', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'nursing-instructor',
    'Nursing Instructor', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'nursing-learner',
    'Nursing Learner', 'active'
)
RETURNING id AS learner_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.nursing_taxonomy_release (
    tenant_id, taxonomy, release_name, release_version,
    status, effective_from, approved_by, approved_at
)
VALUES (
    :'tenant_id', 'NANDA-I', 'Test NANDA-I', 'test-1',
    'active', now(), :'principal_id', now()
)
RETURNING id AS nanda_release_id \gset

INSERT INTO ehr.nursing_taxonomy_release (
    tenant_id, taxonomy, release_name, release_version,
    status, effective_from, approved_by, approved_at
)
VALUES (
    :'tenant_id', 'NIC', 'Test NIC', 'test-1',
    'active', now(), :'principal_id', now()
)
RETURNING id AS nic_release_id \gset

INSERT INTO ehr.nursing_taxonomy_release (
    tenant_id, taxonomy, release_name, release_version,
    status, effective_from, approved_by, approved_at
)
VALUES (
    :'tenant_id', 'NOC', 'Test NOC', 'test-1',
    'active', now(), :'principal_id', now()
)
RETURNING id AS noc_release_id \gset

INSERT INTO ehr.nanda_diagnosis (
    tenant_id, taxonomy_release_id, code, label, domain,
    class, definition, related_factors,
    risk_factors, defining_characteristics, is_active
)
VALUES (
    :'tenant_id', :'nanda_release_id', 'TEST-001',
    'Risk for Falls', 'Safety/Protection', 'Safety',
    'Test nursing diagnosis',
    '[{"factor":"impaired balance"}]',
    '[{"factor":"history of falls"}]',
    '[{"characteristic":"test"}]', true
)
RETURNING id AS nanda_id \gset

INSERT INTO ehr.nic_intervention (
    tenant_id, taxonomy_release_id, code, label,
    definition, activities, is_active
)
VALUES (
    :'tenant_id', :'nic_release_id', 'TEST-NIC-001',
    'Fall Prevention', 'Test intervention',
    '[{"activity":"Assess fall risk"}]', true
)
RETURNING id AS nic_id \gset

INSERT INTO ehr.noc_outcome (
    tenant_id, taxonomy_release_id, code, label,
    definition, indicators, scales, is_active
)
VALUES (
    :'tenant_id', :'noc_release_id', 'TEST-NOC-001',
    'Fall Prevention Behavior',
    'Test outcome',
    '[{"indicator":"uses-call-bell"}]',
    '[{"scale":"never-to-consistently"}]', true
)
RETURNING id AS noc_id \gset

INSERT INTO ehr.nanda_nic_noc_mapping (
    tenant_id, nanda_diagnosis_id, nic_intervention_id,
    noc_outcome_id, evidence_grade, evidence_source,
    status, approved_by, approved_at
)
VALUES (
    :'tenant_id', :'nanda_id', :'nic_id', :'noc_id',
    'test-evidence', 'Test source',
    'approved', :'principal_id', now()
);

INSERT INTO ehr.virtual_scenario (
    tenant_id, slug, title, specialty, complexity,
    status, owner_id
)
VALUES (
    :'tenant_id', 'care-plan-test', 'Care Plan Test',
    'nursing', 'medium', 'approved', :'principal_id'
)
RETURNING id AS scenario_id \gset

INSERT INTO ehr.virtual_scenario_version (
    tenant_id, scenario_id, version, scenario_payload,
    expected_findings, learning_objectives, safety_rules,
    status, effective_from, approved_by, approved_at
)
VALUES (
    :'tenant_id', :'scenario_id', '1.0.0',
    '{"fictional":true}', '[{"finding":"fall risk"}]',
    '[{"objective":"create care plan"}]', '{}',
    'active', now(), :'principal_id', now()
)
RETURNING id AS scenario_version_id \gset

INSERT INTO ehr.virtual_encounter (
    tenant_id, learner_principal_id, instructor_principal_id,
    scenario_version_id, fictional_mrn, fiction_certification,
    phi_guard_result, fictional_demographics,
    adpie_stage, status
)
VALUES (
    :'tenant_id', :'learner_id', :'principal_id',
    :'scenario_version_id', 'FICT-CARE-001', true,
    '{"status":"passed"}',
    '{"initials":"FCT","age":70}',
    'planning', 'active'
)
RETURNING id AS virtual_encounter_id \gset

INSERT INTO ehr.care_plan_draft (
    tenant_id, virtual_encounter_id, draft_type,
    nanda_diagnosis_id, nic_intervention_ids,
    noc_outcome_ids, pes_statement, rationale,
    evaluation, status, human_review_required,
    created_by, reviewed_by, reviewed_at
)
VALUES (
    :'tenant_id', :'virtual_encounter_id',
    'virtual-education', :'nanda_id',
    ARRAY[:'nic_id'::uuid], ARRAY[:'noc_id'::uuid],
    'Risk for Falls related to impaired balance',
    'Test rationale', 'Test evaluation',
    'accepted', true, :'learner_id',
    :'principal_id', now()
);

SELECT 1 / CASE
    WHEN EXISTS (
        SELECT 1
        FROM ehr.search_nanda_diagnoses(
            :'tenant_id', 'Falls', 20, 0
        )
        WHERE label = 'Risk for Falls'
    ) THEN 1
    ELSE 0
END;

\set ON_ERROR_STOP off
SAVEPOINT reviewed_care_plan_mutation;
UPDATE ehr.care_plan_draft
SET pes_statement = 'Unauthorized mutation';
ROLLBACK TO SAVEPOINT reviewed_care_plan_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
