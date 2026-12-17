\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-scheduling-e-f', 'Scheduling E F', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'EF-1', 'Scheduling Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.location (tenant_id, facility_id, code, name, location_type, status)
VALUES (:'tenant_id', :'facility_id', 'CLINIC-1', 'Clinic 1', 'clinic', 'active')
RETURNING id AS location_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'schedule-clinician',
    'Schedule Clinician', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'principal_id', '2233445566',
    'Schedule Clinician', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1995-01-20', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, location_id, patient_id,
    encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', :'patient_id',
    'ambulatory', 'in-progress', now()
)
RETURNING id AS encounter_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.provider_schedule (
    tenant_id, facility_id, provider_id, location_id, timezone,
    valid_from, slot_minutes, capacity, status
)
VALUES (
    :'tenant_id', :'facility_id', :'provider_id', :'location_id',
    'America/New_York', current_date, 30, 1, 'active'
);

INSERT INTO ehr.schedule_resource (
    tenant_id, facility_id, location_id, resource_type,
    name, status, capacity
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', 'room',
    'Room 101', 'active', 1
)
RETURNING id AS room_resource_id \gset

INSERT INTO ehr.appointment (
    tenant_id, facility_id, location_id, patient_id, provider_id,
    status, appointment_type, starts_at, ends_at, timezone
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', :'patient_id',
    :'provider_id', 'booked', 'follow-up',
    now() + interval '1 day', now() + interval '1 day 30 minutes',
    'America/New_York'
)
RETURNING id AS appointment_id \gset

INSERT INTO ehr.appointment_reminder (
    tenant_id, appointment_id, channel, scheduled_at,
    status, unique_key
)
VALUES (
    :'tenant_id', :'appointment_id', 'sms',
    now() + interval '12 hours', 'scheduled', 'reminder-test-1'
);

INSERT INTO ehr.queue_entry (
    tenant_id, facility_id, location_id, patient_id,
    appointment_id, queue_type, status, priority,
    room_resource_id
)
VALUES (
    :'tenant_id', :'facility_id', :'location_id', :'patient_id',
    :'appointment_id', 'clinic', 'waiting', 100,
    :'room_resource_id'
);

INSERT INTO ehr.kiosk_checkin (
    tenant_id, facility_id, appointment_id, patient_id,
    identity_method, identity_verified_at, status,
    consent_snapshot
)
VALUES (
    :'tenant_id', :'facility_id', :'appointment_id', :'patient_id',
    'government-id-plus-dob', now(), 'verified',
    '{"treatmentConsent":"active"}'
);

INSERT INTO ehr.service_request (
    tenant_id, patient_id, encounter_id, requester_id,
    code_system, code, display, category, intent,
    priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://loinc.org', '24331-1',
    'CBC', 'laboratory', 'order', 'routine', 'active'
)
RETURNING id AS service_request_id \gset

INSERT INTO ehr.specimen (
    tenant_id, patient_id, encounter_id, service_request_id,
    specimen_type, accession_number, container_id,
    collected_at, collected_by, received_at, received_by, status,
    chain_of_custody
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'service_request_id',
    'blood', 'ACC-TEST-001', 'CONTAINER-001',
    now(), :'principal_id', now(), :'principal_id', 'received',
    '[{"event":"collected"},{"event":"received"}]'
);

INSERT INTO ehr.observation (
    tenant_id, patient_id, encounter_id, code_system, code,
    display, status, category, effective_at, value_kind,
    value_quantity, value_unit_ucum, criticality,
    critical_result_status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'http://loinc.org', '11558-4', 'Potassium',
    'final', 'laboratory', now(), 'Quantity',
    6.2, 'mmol/L', 'critical', 'pending'
)
RETURNING id AS observation_id \gset

INSERT INTO ehr.critical_result_notification (
    tenant_id, patient_id, observation_id, service_request_id,
    severity, notified_role, recipient_id, notification_channel,
    readback_required, status
)
VALUES (
    :'tenant_id', :'patient_id', :'observation_id',
    :'service_request_id', 'critical', 'provider',
    :'principal_id', 'secure-message', true, 'notified'
)
RETURNING id AS critical_notification_id \gset

UPDATE ehr.critical_result_notification
SET status = 'acknowledged',
    acknowledged_at = now(),
    acknowledged_by = :'principal_id',
    readback_text = 'Provider read back potassium 6.2'
WHERE id = :'critical_notification_id';

UPDATE ehr.critical_result_notification
SET status = 'closed',
    closed_at = now(),
    closed_by = :'principal_id',
    closure_reason = 'Clinical disposition documented'
WHERE id = :'critical_notification_id';

INSERT INTO ehr.referral_loop (
    tenant_id, patient_id, encounter_id, referring_provider_id,
    specialist_provider_id, service_request_id, specialty,
    reason, status, sent_at
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    :'provider_id', :'service_request_id', 'cardiology',
    'Cardiology consultation', 'sent', now()
)
RETURNING id AS referral_id \gset

ROLLBACK;
