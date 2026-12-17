\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-workforce-mn', 'Workforce MN', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'MN-1', 'Workforce Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.location (tenant_id, facility_id, code, name, location_type, status)
VALUES (:'tenant_id', :'facility_id', 'MN-ICU', 'ICU', 'unit', 'active')
RETURNING id AS location_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'workforce-user',
    'Workforce User', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'principal_id', '5566778899',
    'Workforce Provider', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1955-11-12', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, location_id, patient_id,
    encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', :'patient_id',
    'inpatient', 'in-progress', now()
)
RETURNING id AS encounter_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.provider_credential (
    tenant_id, provider_id, credential_type, credential_name,
    issuer, status, issued_at, expires_at, verified_at, verified_by
)
VALUES (
    :'tenant_id', :'provider_id', 'license', 'Medical license',
    'State board', 'verified', current_date,
    current_date + interval '2 years',
    now(), :'principal_id'
);

INSERT INTO ehr.provider_privilege (
    tenant_id, provider_id, facility_id, privilege_code,
    scope, status, effective_from, effective_to,
    approved_by, approved_at
)
VALUES (
    :'tenant_id', :'provider_id', :'facility_id', 'INPATIENT',
    '{"scope":"admission-and-care"}', 'approved',
    now(), now() + interval '2 years',
    :'principal_id', now()
);

INSERT INTO ehr.staff_shift_assignment (
    tenant_id, facility_id, principal_id, location_id,
    shift_start, shift_end, role_at_shift,
    fatigue_score, fatigue_policy_version, status
)
VALUES (
    :'tenant_id', :'facility_id', :'principal_id', :'location_id',
    now(), now() + interval '8 hours', 'charge-nurse',
    2.5, 'fatigue-policy-1', 'scheduled'
);

INSERT INTO ehr.item_master (
    tenant_id, item_code, item_name, category,
    udi_device_identifier, unit_of_measure, status
)
VALUES (
    :'tenant_id', 'SUPPLY-MN-1', 'Test supply',
    'supplies', 'UDI-MN-TEST', 'each', 'active'
)
RETURNING id AS item_id \gset

INSERT INTO ehr.inventory_lot (
    tenant_id, facility_id, item_id, lot_number,
    expiration_date, quantity, reorder_point, status
)
VALUES (
    :'tenant_id', :'facility_id', :'item_id', 'LOT-MN-1',
    current_date + interval '1 year', 25, 5, 'available'
);

INSERT INTO ehr.equipment_asset (
    tenant_id, facility_id, location_id, asset_tag,
    asset_name, equipment_type, maintenance_status,
    next_maintenance_at
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', 'ASSET-1',
    'Ventilator', 'ventilator', 'operational',
    now() + interval '30 days'
);

INSERT INTO ehr.bed_assignment (
    tenant_id, facility_id, location_id, patient_id,
    encounter_id, bed_status, assigned_at, acuity
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', :'patient_id',
    :'encounter_id', 'occupied', now(), 3
);

INSERT INTO ehr.quality_measure_release (
    tenant_id, measure_id, measure_version, measure_family,
    specification, status, effective_from,
    owner_id, approved_by
)
VALUES (
    :'tenant_id', 'TEST-EQM-001', '1.0.0', 'eCQM',
    '{"population":"test"}', 'active', current_date,
    :'principal_id', :'principal_id'
)
RETURNING id AS measure_release_id \gset

INSERT INTO ehr.quality_measure_result (
    tenant_id, patient_id, encounter_id, measure_release_id,
    reporting_period_start, reporting_period_end,
    numerator, denominator, exclusion,
    gap_status, calculated_value, calculated_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    :'measure_release_id', current_date - interval '1 year',
    current_date, true, true, false,
    'closed', 1.0, 'quality-engine'
);

INSERT INTO ehr.patient_attribution (
    tenant_id, patient_id, payer_code, provider_id,
    facility_id, risk_score, risk_model,
    risk_model_version, effective_from, status
)
VALUES (
    :'tenant_id', :'patient_id', 'PAYER-MN',
    :'provider_id', :'facility_id', 0.72,
    'test-risk-model', '1.0.0', current_date, 'active'
);

INSERT INTO ehr.gap_in_care (
    tenant_id, patient_id, measure_release_id,
    gap_type, gap_status, due_at, assigned_to
)
VALUES (
    :'tenant_id', :'patient_id', :'measure_release_id',
    'screening', 'open', now() + interval '30 days',
    :'principal_id'
);

INSERT INTO ehr.deidentified_dataset (
    tenant_id, dataset_name, purpose,
    deidentification_method, deidentification_version,
    small_cell_threshold, reidentification_risk_assessment,
    approved_by, approved_at, status
)
VALUES (
    :'tenant_id', 'Quality Deidentified Dataset',
    'quality-measurement', 'Safe Harbor candidate',
    '1.0.0', 11,
    '{"review":"required"}',
    :'principal_id', now(), 'approved'
)
RETURNING id AS dataset_id \gset

INSERT INTO ehr.report_job (
    tenant_id, report_name, report_version,
    report_parameters, requester_id, dataset_id,
    output_format, status, completed_at
)
VALUES (
    :'tenant_id', 'Quality Gap Report', '1.0.0',
    '{"measure":"TEST-EQM-001"}',
    :'principal_id', :'dataset_id',
    'csv', 'completed', now()
)
RETURNING id AS report_job_id \gset

INSERT INTO ehr.report_access_event (
    tenant_id, report_job_id, actor_principal_id,
    action, outcome, purpose, correlation_id
)
VALUES (
    :'tenant_id', :'report_job_id', :'principal_id',
    'download', 'success', 'quality-review',
    gen_random_uuid()
);

\set ON_ERROR_STOP off
SAVEPOINT quality_result_mutation;
UPDATE ehr.quality_measure_result
SET calculated_value = 0.0;
ROLLBACK TO SAVEPOINT quality_result_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
