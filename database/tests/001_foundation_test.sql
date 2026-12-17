\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-a', 'Tenant A', 'us-east', 'active')
RETURNING id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'id', '1990-01-01', 'active')
RETURNING id \gset patient_a

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'id', '1990-01-02', 'active')
RETURNING id \gset patient_b

INSERT INTO ehr.patient_match_review (
    tenant_id, candidate_patient_a, candidate_patient_b,
    algorithm_version, confidence, rationale_codes, disposition
)
VALUES (
    :'id', :'patient_a', :'patient_b',
    'empi-test-1', 0.5000,
    ARRAY['shared-demographic'], 'pending'
);

SET LOCAL ROLE ehr_app;

SELECT set_config('ehr.tenant_id', :'id', true);

SELECT 1 / CASE
    WHEN EXISTS (
        SELECT 1
        FROM ehr.patient_match_review
        WHERE tenant_id = :'id'
          AND disposition = 'pending'
    ) THEN 1
    ELSE 0
END;

ROLLBACK;
