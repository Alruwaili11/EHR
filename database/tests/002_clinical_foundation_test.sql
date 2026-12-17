\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-b', 'Tenant B', 'us-west', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'B-1', 'Tenant B Facility', 'America/Los_Angeles', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1985-03-10', 'active')
RETURNING id AS patient_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.location (
    tenant_id, facility_id, code, name, location_type, status
)
VALUES (
    :'tenant_id', :'facility_id', 'ED-1', 'Emergency Department', 'ed', 'active'
);

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id', 'emergency', 'in-progress', now()
);

INSERT INTO ehr.problem (
    tenant_id, patient_id, code_system, code, display,
    clinical_status, verification_status, status
)
VALUES (
    :'tenant_id', :'patient_id',
    'http://snomed.info/sct', '22298006',
    'Myocardial infarction', 'active', 'confirmed', 'active'
);

DO $$
BEGIN
    BEGIN
        INSERT INTO ehr.location (
            tenant_id, facility_id, code, name, location_type, status
        )
        VALUES (
            '00000000-0000-0000-0000-000000000000',
            '00000000-0000-0000-0000-000000000000',
            'CROSS-TENANT',
            'Must Be Denied',
            'test',
            'active'
        );
        RAISE EXCEPTION 'cross-tenant insert was not denied';
    EXCEPTION
        WHEN insufficient_privilege OR foreign_key_violation THEN NULL;
    END;
END
$$;

ROLLBACK;
