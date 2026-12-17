\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-med-safety', 'Medication Safety Tenant', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'pharmacist-1',
    'Test Pharmacist', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1988-05-10', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.facility (
    tenant_id, code, name, timezone, country_code, status
)
VALUES (
    :'tenant_id', 'MS-1', 'Medication Safety Facility',
    'America/New_York', 'US', 'active'
)
RETURNING id AS facility_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id',
    'ambulatory', 'in-progress', now()
)
RETURNING id AS encounter_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'principal_id', '6677889900',
    'Test Provider', 'active'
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
    '860975', 'Test medication',
    10, 'mg', 'oral', 'routine', 'draft'
)
RETURNING id AS medication_order_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.medication_safety_rule_release (
    tenant_id, rule_key, rule_version, rule_type, display_name,
    intended_use, evidence_grade, limitations, applicable_scope,
    severity, disposition, status, effective_from,
    clinical_owner_id, pharmacy_owner_id, approved_by, approved_at
)
VALUES (
    :'tenant_id', 'TEST-DOSE-RANGE', '1.0.0', 'dose-range',
    'Test dose-range rule',
    'Warn only in this test environment',
    'test-evidence', '[{"limitation":"not-clinical"}]',
    '{"formulary":"test"}',
    'warning', 'require-confirmation', 'active',
    now(), :'principal_id', :'principal_id',
    :'principal_id', now()
)
RETURNING id AS rule_release_id \gset

INSERT INTO ehr.medication_safety_evaluation (
    tenant_id, patient_id, medication_order_id, encounter_id,
    rule_release_id, evaluation_type, result, severity,
    matched_entities, evidence, recommendation,
    rule_input_hash, evaluated_by_service, correlation_id
)
VALUES (
    :'tenant_id', :'patient_id', :'medication_order_id', :'encounter_id',
    :'rule_release_id', 'dose-range', 'alert', 'warning',
    '[{"kind":"dose","value":10}]',
    '{"source":"test-vector"}',
    'Confirm dose with local formulary',
    decode(repeat('60', 32), 'hex'),
    'test-safety-engine', gen_random_uuid()
)
RETURNING id AS evaluation_id \gset

INSERT INTO ehr.medication_safety_override (
    tenant_id, evaluation_id, patient_id, medication_order_id,
    override_reason, override_category, overridden_by,
    override_status
)
VALUES (
    :'tenant_id', :'evaluation_id', :'patient_id',
    :'medication_order_id',
    'Test clinical review confirmed the dose',
    'clinical-judgment', :'principal_id', 'recorded'
);

INSERT INTO ehr.medication_safety_test_vector (
    tenant_id, rule_release_id, vector_name, vector_kind,
    input_payload, expected_result, expected_severity,
    status
)
VALUES (
    :'tenant_id', :'rule_release_id',
    'Boundary test', 'boundary',
    '{"dose":10}', 'no-alert', 'info', 'validated'
);

\set ON_ERROR_STOP off
SAVEPOINT immutable_evaluation;
UPDATE ehr.medication_safety_evaluation
SET result = 'cancelled';
ROLLBACK TO SAVEPOINT immutable_evaluation;
\set ON_ERROR_STOP on

\set ON_ERROR_STOP off
SAVEPOINT invalid_hard_stop_override;
INSERT INTO ehr.medication_safety_evaluation (
    tenant_id, patient_id, medication_order_id, encounter_id,
    rule_release_id, evaluation_type, result, severity,
    evaluated_by_service, correlation_id
)
VALUES (
    :'tenant_id', :'patient_id', :'medication_order_id', :'encounter_id',
    :'rule_release_id', 'dose-range', 'hard-stop', 'hard-stop',
    'test-safety-engine', gen_random_uuid()
)
RETURNING id AS hard_stop_evaluation_id \gset

INSERT INTO ehr.medication_safety_override (
    tenant_id, evaluation_id, patient_id, medication_order_id,
    override_reason, override_category, overridden_by,
    override_status
)
VALUES (
    :'tenant_id', :'hard_stop_evaluation_id', :'patient_id',
    :'medication_order_id',
    'Test formulary exception',
    'formulary', :'principal_id', 'recorded'
);
ROLLBACK TO SAVEPOINT invalid_hard_stop_override;
\set ON_ERROR_STOP on

ROLLBACK;
