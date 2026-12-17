\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-security', 'Tenant Security', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'SEC-1', 'Security Test Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id',
    'https://idp.example.test',
    'provider-1',
    'Test Provider',
    'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1992-06-01', 'active')
RETURNING id AS patient_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.principal_facility_assignment (
    tenant_id, principal_id, facility_id, assignment_type, status
)
VALUES (
    :'tenant_id', :'principal_id', :'facility_id', 'employee', 'active'
);

INSERT INTO ehr.break_glass_grant (
    tenant_id, principal_id, patient_id, facility_id,
    reason, purpose, status, expires_at
)
VALUES (
    :'tenant_id', :'principal_id', :'patient_id', :'facility_id',
    'Immediate threat to life', 'Emergency clinical care',
    'active', now() + interval '30 minutes'
);

INSERT INTO ehr.audit_event (
    tenant_id, facility_id, actor_principal_id, patient_id,
    action, resource_type, resource_id, outcome, purpose,
    policy_version, correlation_id, source_service, event_hash
)
VALUES (
    :'tenant_id', :'facility_id', :'principal_id', :'patient_id',
    'BREAK_GLASS_ACTIVATE', 'break_glass_grant', gen_random_uuid(),
    'success', 'Emergency clinical care', 'phase3-test-v1',
    gen_random_uuid(), 'phase3-test',
    decode(repeat('00', 32), 'hex')
);

SELECT 1 / CASE
    WHEN EXISTS (
        SELECT 1
        FROM ehr.break_glass_grant
        WHERE tenant_id = :'tenant_id'
          AND patient_id = :'patient_id'
          AND status = 'active'
    ) THEN 1
    ELSE 0
END;

DO $$
BEGIN
    BEGIN
        UPDATE ehr.audit_event
        SET outcome = 'denied';
        RAISE EXCEPTION 'audit mutation was not denied';
    EXCEPTION
        WHEN insufficient_privilege THEN
            NULL;
        WHEN raise_exception THEN
            IF SQLERRM <> 'ehr.audit_event is append-only' THEN
                RAISE;
            END IF;
    END;
END
$$;

ROLLBACK;
