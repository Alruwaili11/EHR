\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-nursing-c', 'Nursing C', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'NC-1', 'Nursing C Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'nurse-c',
    'Nurse C', 'active'
)
RETURNING id AS nurse_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1988-04-22', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id', 'inpatient',
    'in-progress', now()
)
RETURNING id AS encounter_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'nurse_id', '9876543210', 'Nurse C', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.medication_order (
    tenant_id, patient_id, encounter_id, prescriber_id,
    medication_code_system, medication_code, medication_display,
    dose_quantity, dose_unit_ucum, route_code, priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://www.nlm.nih.gov/research/umls/rxnorm',
    '860975', 'Test inpatient medication',
    10, 'mg', 'oral', 'routine', 'active'
)
RETURNING id AS medication_order_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.nursing_assessment (
    tenant_id, patient_id, encounter_id, assessment_type,
    findings, score_snapshot, signed_by, signed_at, status, completed_at
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'shift',
    '{"neurological":"alert","pain":"2"}',
    '{"pain":2}',
    :'nurse_id', now(), 'signed', now()
);

INSERT INTO ehr.risk_assessment (
    tenant_id, patient_id, encounter_id, instrument,
    instrument_version, score, risk_level, responses,
    reassessment_due_at, escalation_required, escalated_at,
    escalated_to, assessed_by, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'Morse',
    '1.0.0', 55, 'high', '{"historyOfFalls":true}',
    now() + interval '12 hours', true, now(),
    :'nurse_id',
    :'nurse_id', 'final'
);

INSERT INTO ehr.care_plan (
    tenant_id, patient_id, encounter_id, nursing_diagnosis,
    goal, interventions, evaluation, status, owner_id
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'Risk for falls', 'No falls during stay',
    '[{"action":"bed alarm","frequency":"continuous"}]',
    'Patient remains free of falls', 'active', :'nurse_id'
);

INSERT INTO ehr.mar_administration (
    tenant_id, patient_id, encounter_id, medication_order_id,
    scheduled_at, administered_at, outcome, administered_by,
    barcode_used, right_patient_verified, right_medication_verified,
    right_dose_verified, right_route_verified, right_time_verified,
    status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'medication_order_id',
    now(), now(), 'administered', :'nurse_id',
    true, true, true, true, true, true, 'recorded'
);

INSERT INTO ehr.intake_output (
    tenant_id, patient_id, encounter_id, record_type,
    category, quantity, unit_ucum, observed_at, recorded_by, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'intake',
    'oral', 240, 'mL', now(), :'nurse_id', 'recorded'
);

INSERT INTO ehr.nursing_weight (
    tenant_id, patient_id, encounter_id, weight_quantity,
    weight_unit_ucum, measured_at, measured_by, source, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 72.5,
    'kg', now(), :'nurse_id', 'bed-scale', 'recorded'
);

INSERT INTO ehr.nursing_handoff (
    tenant_id, patient_id, encounter_id, from_principal_id,
    to_principal_id, situation, background, assessment,
    recommendation, readback_by, readback_at, handoff_status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'nurse_id',
    :'nurse_id', 'Stable post-admission', 'New admission',
    'Fall risk elevated', 'Continue bed safety',
    :'nurse_id', now(), 'completed'
);

INSERT INTO ehr.nursing_discharge_plan (
    tenant_id, patient_id, encounter_id, plan_status,
    follow_up_required, follow_up_at, owner_id
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'active',
    true, now() + interval '7 days', :'nurse_id'
);

INSERT INTO ehr.nursing_task (
    tenant_id, patient_id, encounter_id, task_type,
    priority, due_at, assigned_to, status, acuity, workload_minutes
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'hourly-rounding',
    'routine', now() + interval '1 hour', :'nurse_id',
    'pending', 3, 15
);

INSERT INTO ehr.device_line (
    tenant_id, patient_id, encounter_id, device_type,
    anatomic_location, inserted_at, status, inserted_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'peripheral-IV',
    'right forearm', now(), 'in-use', :'nurse_id'
);

INSERT INTO ehr.isolation_precaution (
    tenant_id, patient_id, encounter_id, precaution_type,
    started_at, status, ordered_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'contact',
    now(), 'active', :'nurse_id'
);

DO $$
BEGIN
    BEGIN
        UPDATE ehr.mar_administration
        SET outcome = 'held';
        RAISE EXCEPTION 'MAR outcome mutation was not denied';
    EXCEPTION
        WHEN insufficient_privilege THEN NULL;
        WHEN raise_exception THEN
            IF SQLERRM <> 'signed nursing records and MAR outcomes are immutable' THEN
                RAISE;
            END IF;
    END;
END
$$;

\set ON_ERROR_STOP off
INSERT INTO ehr.mar_administration (
    tenant_id, patient_id, encounter_id, medication_order_id,
    administered_at, outcome, administered_by,
    right_patient_verified, right_medication_verified,
    right_dose_verified, right_route_verified,
    right_time_verified, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'medication_order_id',
    now(), 'administered', :'nurse_id',
    true, false, true, true, true, 'recorded'
);
\set ON_ERROR_STOP on

ROLLBACK;
