\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-specialty-d', 'Specialty D', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'SD-1', 'Specialty D Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'specialty-d-clinician',
    'Specialty D Clinician', 'active'
)
RETURNING id AS clinician_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'clinician_id', '1122334455',
    'Specialty D Clinician', 'active'
)
RETURNING id AS clinician_provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '2010-02-14', 'active')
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

INSERT INTO ehr.specialty_episode (
    tenant_id, patient_id, encounter_id, specialty_type,
    status, started_at, configuration_version
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'pediatrics',
    'active', now(), 'peds-config-1.0.0'
);

INSERT INTO ehr.ed_tracking_event (
    tenant_id, patient_id, encounter_id, event_type, acuity,
    triage_data, provisional_identity, recorded_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'triage', 3,
    '{"pain":5,"respiratoryRate":22}', true, :'clinician_id'
);

INSERT INTO ehr.perioperative_case (
    tenant_id, patient_id, encounter_id, procedure_code,
    procedure_display, case_status, scheduled_at, surgeon_id,
    implant_devices, checklist
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', '47562',
    'Test laparoscopic procedure', 'scheduled', now(),
    :'clinician_provider_id',
    '[{"udi":"UDI-TEST","status":"planned"}]',
    '{"time-out":"pending"}'
);

INSERT INTO ehr.pregnancy_episode (
    tenant_id, patient_id, encounter_id, estimated_delivery_date,
    gravidity, parity, risk_factors, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    '2027-01-10', 2, 1, '[]', 'active'
);

INSERT INTO ehr.pediatric_profile (
    tenant_id, patient_id, guardian_authority,
    growth_chart_standard, growth_chart_release, percentile_method,
    confidentiality_category, dose_policy_version, status
)
VALUES (
    :'tenant_id', :'patient_id',
    '[{"relationship":"guardian","scope":"consent-and-treatment"}]',
    'CDC', '2022', 'WHO-z-score',
    'minor-confidentiality-review', 'peds-dose-policy-1', 'active'
);

INSERT INTO ehr.behavioral_health_episode (
    tenant_id, patient_id, encounter_id, episode_type,
    note_format, psychotherapy_segmented, part2_record,
    screening, care_coordination, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'outpatient',
    'BIRP', true, false,
    '{"phq9":{"score":8}}',
    '[{"action":"coordinate-primary-care"}]', 'active'
);

INSERT INTO ehr.dental_anatomy_finding (
    tenant_id, patient_id, encounter_id, tooth_number,
    surface, anatomy_code, finding_code, status, recorded_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', '14',
    'MOD', 'tooth', 'caries', 'present', :'clinician_id'
);

INSERT INTO ehr.dental_treatment_plan (
    tenant_id, patient_id, encounter_id, procedures, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    '[{"code":"D2140","tooth":"14"}]', 'draft'
);

INSERT INTO ehr.ltpac_assessment (
    tenant_id, patient_id, encounter_id, operating_model,
    instrument_code, instrument_version, effective_from,
    assessment_payload, regulatory_due_at, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'home-health-oasis',
    'OASIS-D1', '1.0.0', now(),
    '{"mobility":"requires-assistance"}',
    now() + interval '30 days', 'draft'
);

INSERT INTO ehr.telehealth_visit (
    tenant_id, patient_id, appointment_id, encounter_id,
    modality, provider_id, visit_status, identity_verified_at,
    identity_verification_method, location_of_patient,
    location_of_provider, platform
)
VALUES (
    :'tenant_id', :'patient_id', NULL, :'encounter_id',
    'video', :'clinician_provider_id', 'scheduled', now(),
    'identity-verification-workflow',
    'patient-home', 'clinical-facility', 'approved-platform'
);

INSERT INTO ehr.secure_message (
    tenant_id, patient_id, sender_principal_id,
    recipient_principal_id, thread_id, subject,
    sensitivity_category, status, sent_at
)
VALUES (
    :'tenant_id', :'patient_id', :'clinician_id',
    :'clinician_id', gen_random_uuid(), 'Test secure message',
    'general', 'sent', now()
);

INSERT INTO ehr.inventory_item (
    tenant_id, facility_id, item_code, item_name,
    item_category, udi_device_identifier, lot_number,
    expiration_date, quantity, reorder_point, status
)
VALUES (
    :'tenant_id', :'facility_id', 'SUPPLY-001', 'Test supply',
    'supplies', 'UDI-TEST', 'LOT-TEST',
    '2027-12-31', 10, 3, 'active'
);

\set ON_ERROR_STOP off
SAVEPOINT part2_negative;
INSERT INTO ehr.behavioral_health_episode (
    tenant_id, patient_id, encounter_id, episode_type,
    note_format, psychotherapy_segmented, part2_record,
    status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'SUD',
    'DAP', true, true, 'active'
);
ROLLBACK TO SAVEPOINT part2_negative;

SAVEPOINT inventory_negative;
INSERT INTO ehr.inventory_item (
    tenant_id, facility_id, item_code, item_name,
    item_category, quantity, status
)
VALUES (
    :'tenant_id', :'facility_id', 'SUPPLY-NEG',
    'Negative inventory', 'supplies', -1, 'active'
);
ROLLBACK TO SAVEPOINT inventory_negative;
\set ON_ERROR_STOP on

ROLLBACK;
