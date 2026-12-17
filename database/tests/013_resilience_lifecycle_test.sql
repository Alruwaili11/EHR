\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-resilience-op', 'Resilience OP', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'OP-1', 'Resilience Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'recovery-owner',
    'Recovery Owner', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1960-10-08', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id', 'ambulatory',
    'in-progress', now()
)
RETURNING id AS encounter_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.downtime_event (
    tenant_id, facility_id, outage_type, mode,
    declared_by, reason, recovery_target_at,
    go_live_owner_id, status, drill
)
VALUES (
    :'tenant_id', :'facility_id', 'planned', 'offline-documentation',
    :'principal_id', 'Test planned outage',
    now() + interval '2 hours', :'principal_id',
    'active', true
)
RETURNING id AS downtime_event_id \gset

INSERT INTO ehr.downtime_form (
    tenant_id, downtime_event_id, patient_id, encounter_id,
    form_type, form_version, form_payload, two_identifier_verified,
    recorded_by, reconciliation_status
)
VALUES (
    :'tenant_id', :'downtime_event_id', :'patient_id', :'encounter_id',
    'medication-administration', '1.0.0',
    '{"medication":"test","dose":"10 mg"}', true,
    :'principal_id', 'unreconciled'
);

INSERT INTO ehr.offline_document (
    tenant_id, patient_id, encounter_id, facility_id,
    local_record_id, content_sha256, created_locally_at,
    author_principal_id, sync_status, reconciliation_status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'facility_id',
    'offline-record-1', decode(repeat('40', 32), 'hex'),
    now(), :'principal_id', 'pending', 'not-authoritative'
);

INSERT INTO ehr.mobile_device (
    tenant_id, principal_id, device_id_hash,
    device_class, enrollment_status, containerized,
    os_version, patch_status
)
VALUES (
    :'tenant_id', :'principal_id', decode(repeat('41', 32), 'hex'),
    'byod', 'enrolled', true, 'test-os', 'current'
);

INSERT INTO ehr.backup_restore_test (
    tenant_id, test_name, environment, backup_snapshot_id,
    started_at, completed_at, rto_objective, rpo_objective,
    measured_rto, measured_rpo, result,
    restore_notes, performed_by
)
VALUES (
    :'tenant_id', 'Quarterly restore test', 'isolated-recovery',
    'snapshot-test-1', now() - interval '1 hour', now(),
    interval '4 hours', interval '5 minutes',
    interval '45 minutes', interval '3 minutes',
    'passed', 'Restore validated',
    :'principal_id'
);

INSERT INTO ehr.retention_policy (
    tenant_id, jurisdiction, record_type, retention_period,
    archive_after, purge_allowed, status,
    effective_from, approved_by
)
VALUES (
    :'tenant_id', 'US', 'clinical-document',
    interval '7 years', interval '1 year',
    true, 'approved', now(), :'principal_id'
)
RETURNING id AS retention_policy_id \gset

INSERT INTO ehr.retention_assignment (
    tenant_id, resource_type, resource_id, patient_id,
    policy_id, archive_at, purge_eligible_at,
    hold_status, status
)
VALUES (
    :'tenant_id', 'ClinicalNote', gen_random_uuid(), :'patient_id',
    :'retention_policy_id', now() + interval '1 year',
    now() + interval '7 years', 'active', 'active'
);

INSERT INTO ehr.legal_hold (
    tenant_id, hold_name, hold_basis, jurisdiction,
    status, created_by
)
VALUES (
    :'tenant_id', 'Litigation Hold Test', 'Active legal matter',
    'US', 'active', :'principal_id'
)
RETURNING id AS legal_hold_id \gset

INSERT INTO ehr.legal_hold_resource (
    tenant_id, hold_id, resource_type, resource_id,
    patient_id, status, added_by
)
VALUES (
    :'tenant_id', :'legal_hold_id', 'ClinicalNote',
    gen_random_uuid(), :'patient_id', 'active', :'principal_id'
);

INSERT INTO ehr.purge_request (
    tenant_id, resource_type, resource_id, patient_id,
    policy_id, requested_by, reason, status
)
VALUES (
    :'tenant_id', 'ClinicalNote', gen_random_uuid(), :'patient_id',
    :'retention_policy_id', :'principal_id',
    'Retention period reached', 'hold-check'
);

INSERT INTO ehr.vendor_exit_export (
    tenant_id, export_format, scope, status,
    requested_by, validation_result
)
VALUES (
    :'tenant_id', 'machine-readable',
    '{"scope":"continuity-of-care"}', 'validated',
    :'principal_id', '{"recordCount":"pending-reconciliation"}'
);

\set ON_ERROR_STOP off
SAVEPOINT active_hold_purge;
UPDATE ehr.purge_request
SET status = 'approved',
    approved_at = now(),
    approved_by = :'principal_id'
WHERE status = 'hold-check';
ROLLBACK TO SAVEPOINT active_hold_purge;
\set ON_ERROR_STOP on

ROLLBACK;
