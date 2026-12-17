\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-transition-gh', 'Transition GH', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'GH-1', 'Transition Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.location (tenant_id, facility_id, code, name, location_type, status)
VALUES (:'tenant_id', :'facility_id', 'GH-DISCHARGE', 'Discharge Unit', 'unit', 'active')
RETURNING id AS location_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'transition-gh-user',
    'Transition GH User', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'principal_id', '3344556677',
    'Transition GH Provider', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1973-09-05', 'active')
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

INSERT INTO ehr.coverage (
    tenant_id, patient_id, payer_code, plan_code, status,
    effective_from
)
VALUES (
    :'tenant_id', :'patient_id', 'PAYER-TEST', 'PLAN-TEST',
    'active', current_date
)
RETURNING id AS coverage_id \gset

INSERT INTO ehr.medication_order (
    tenant_id, patient_id, encounter_id, prescriber_id,
    medication_code_system, medication_code, medication_display,
    dose_quantity, dose_unit_ucum, route_code, priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://www.nlm.nih.gov/research/umls/rxnorm',
    '860975', 'Transition medication',
    10, 'mg', 'oral', 'routine', 'active'
)
RETURNING id AS medication_order_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.transition_episode (
    tenant_id, patient_id, encounter_id, transition_type,
    to_location_id, occurred_at, status, actor_id
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'discharge',
    :'location_id', now(), 'completed', :'principal_id'
)
RETURNING id AS transition_episode_id \gset

INSERT INTO ehr.discharge_medication_list (
    tenant_id, patient_id, encounter_id, transition_episode_id,
    medication_order_id, disposition, instructions,
    reconciled_by, reconciled_at, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    :'transition_episode_id', :'medication_order_id',
    'continue', 'Continue as prescribed',
    :'principal_id', now(), 'final'
);

INSERT INTO ehr.care_management_registry (
    tenant_id, patient_id, registry_type, risk_tier,
    care_manager_id, enrolled_at, gaps, goals, status
)
VALUES (
    :'tenant_id', :'patient_id', 'chronic-care', 'high',
    :'principal_id', now(),
    '[{"gap":"HbA1c overdue"}]',
    '[{"goal":"complete follow-up"}]', 'active'
);

INSERT INTO ehr.sdoh_assessment (
    tenant_id, patient_id, encounter_id, instrument_code,
    instrument_version, responses, needs, assessed_by,
    referral_status, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'PRAPARE', '1.0.0',
    '{"housing":"unstable"}',
    '[{"need":"housing assistance"}]',
    :'principal_id',
    '{"status":"not-yet-referred"}', 'final'
);

INSERT INTO ehr.post_discharge_outreach (
    tenant_id, patient_id, transition_episode_id,
    outreach_type, scheduled_at, assigned_to, status
)
VALUES (
    :'tenant_id', :'patient_id', :'transition_episode_id',
    'phone-follow-up', now() + interval '48 hours',
    :'principal_id', 'planned'
);

INSERT INTO ehr.eligibility_check (
    tenant_id, patient_id, coverage_id, payer_code,
    status, correlation_id
)
VALUES (
    :'tenant_id', :'patient_id', :'coverage_id', 'PAYER-TEST',
    'active', gen_random_uuid()
);

INSERT INTO ehr.charge (
    tenant_id, patient_id, encounter_id, procedure_code,
    modifier_codes, diagnosis_codes, units, charge_amount,
    currency_code, facility_id, provider_id, place_of_service, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', '99214',
    ARRAY['25'], ARRAY['I10'], 1, 250.00,
    'USD', :'facility_id', :'provider_id', '11', 'captured'
)
RETURNING id AS charge_id \gset

INSERT INTO ehr.claim (
    tenant_id, patient_id, coverage_id, facility_id,
    claim_type, claim_control_number, status,
    submitted_at, total_charge
)
VALUES (
    :'tenant_id', :'patient_id', :'coverage_id', :'facility_id',
    '837p', 'CLAIM-TEST-001', 'submitted',
    now(), 250.00
)
RETURNING id AS claim_id \gset

INSERT INTO ehr.claim_line (
    tenant_id, claim_id, charge_id, line_number,
    procedure_code, modifier_codes, diagnosis_codes,
    units, charge_amount, status
)
VALUES (
    :'tenant_id', :'claim_id', :'charge_id', 1,
    '99214', ARRAY['25'], ARRAY['I10'], 1, 250.00,
    'submitted'
);

INSERT INTO ehr.patient_balance (
    tenant_id, patient_id, claim_id, balance_type,
    original_amount, current_amount, status
)
VALUES (
    :'tenant_id', :'patient_id', :'claim_id', 'copay',
    50.00, 50.00, 'open'
)
RETURNING id AS balance_id \gset

INSERT INTO ehr.patient_payment (
    tenant_id, patient_id, balance_id, payment_method,
    amount, posted_at, status, idempotency_key
)
VALUES (
    :'tenant_id', :'patient_id', :'balance_id', 'card',
    20.00, now(), 'posted', gen_random_uuid()
);

INSERT INTO ehr.payment_plan (
    tenant_id, patient_id, balance_id, plan_status,
    total_amount, installment_amount, frequency,
    start_date, approved_by
)
VALUES (
    :'tenant_id', :'patient_id', :'balance_id', 'active',
    30.00, 10.00, 'monthly', current_date, :'principal_id'
);

\set ON_ERROR_STOP off
SAVEPOINT submitted_claim_mutation;
UPDATE ehr.claim
SET total_charge = 999.00
WHERE id = :'claim_id';
ROLLBACK TO SAVEPOINT submitted_claim_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
