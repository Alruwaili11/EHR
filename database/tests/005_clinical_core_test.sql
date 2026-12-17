\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-clinical-b', 'Clinical B', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'CB-1', 'Clinical B Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'clinical-b-provider',
    'Clinical B Provider', 'active'
)
RETURNING id AS provider_principal_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'provider_principal_id', '1234567890',
    'Clinical B Provider', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '2018-05-10', 'active')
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

INSERT INTO ehr.note_template (
    tenant_id, code, name, note_type, version, status, owner_id,
    content, schema
)
VALUES (
    :'tenant_id', 'SOAP-PEDS', 'Pediatric SOAP',
    'soap', '1.0.0', 'active', :'provider_principal_id',
    '{"sections":["subjective","objective","assessment","plan"]}',
    '{"required":["subjective","assessment","plan"]}'
);

INSERT INTO ehr.clinical_note (
    tenant_id, patient_id, encounter_id, note_type, author_id,
    title, content_sha256, status, signed_at, signed_by
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'soap',
    :'provider_principal_id', 'Pediatric SOAP',
    decode(repeat('10', 32), 'hex'), 'signed',
    now(), :'provider_principal_id'
)
RETURNING id AS signed_note_id \gset

INSERT INTO ehr.clinical_note_revision (
    tenant_id, note_id, revision_number, content_sha256,
    changed_by, revision_type
)
VALUES (
    :'tenant_id', :'signed_note_id', 1,
    decode(repeat('10', 32), 'hex'),
    :'provider_principal_id', 'cosign'
);

INSERT INTO ehr.medication_order (
    tenant_id, patient_id, encounter_id, prescriber_id,
    medication_code_system, medication_code, medication_display,
    dose_quantity, dose_unit_ucum, route_code,
    pediatric, high_alert, verified_weight_kg, weight_verified_at,
    weight_verifier_id, priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://www.nlm.nih.gov/research/umls/rxnorm',
    '860975', 'Test pediatric medication',
    5, 'mg', 'oral',
    true, true, 18.2, now(), :'provider_principal_id',
    'routine', 'draft'
)
RETURNING id AS medication_order_id \gset

INSERT INTO ehr.medication_safety_check (
    tenant_id, patient_id, medication_order_id, encounter_id,
    check_type, severity, result, rule_id, rule_version,
    evidence, correlation_id
)
VALUES (
    :'tenant_id', :'patient_id', :'medication_order_id', :'encounter_id',
    'pediatric', 'warning', 'alert', 'PED-DOSE-001', '1.0.0',
    '{"weightKg":18.2,"doseMg":5}', gen_random_uuid()
);

INSERT INTO ehr.immunization (
    tenant_id, patient_id, encounter_id, vaccine_code_system,
    vaccine_code, vaccine_display, status, occurrence_at,
    performer_id, lot_number, route_code, dose_quantity,
    dose_unit_ucum, report_source
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'http://hl7.org/fhir/sid/cvx', '141', 'Influenza',
    'completed', now(), :'provider_id', 'LOT-TEST',
    'intramuscular', 0.5, 'mL', 'clinic'
);

INSERT INTO ehr.advance_directive (
    tenant_id, patient_id, directive_type, status, source
)
VALUES (
    :'tenant_id', :'patient_id', 'POLST', 'active', 'patient-attested'
);

INSERT INTO ehr.code_status (
    tenant_id, patient_id, encounter_id, status_code,
    status_display, verified_by, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'FULL',
    'Full code', :'provider_principal_id', 'active'
);

DO $$
BEGIN
    BEGIN
        UPDATE ehr.clinical_note
        SET title = 'unauthorized signed-note mutation'
        WHERE status = 'signed';
        RAISE EXCEPTION 'signed clinical note mutation was not denied';
    EXCEPTION
        WHEN insufficient_privilege THEN NULL;
        WHEN raise_exception THEN
            IF SQLERRM <> 'signed clinical core history is append-only' THEN
                RAISE;
            END IF;
    END;

END
$$;

\set ON_ERROR_STOP off
INSERT INTO ehr.medication_order (
    tenant_id, patient_id, encounter_id, prescriber_id,
    medication_code_system, medication_code, medication_display,
    dose_quantity, dose_unit_ucum, route_code,
    pediatric, priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://www.nlm.nih.gov/research/umls/rxnorm',
    '860975', 'Unsafe pediatric medication',
    5, 'mg', 'oral', true, 'routine', 'draft'
);
\set ON_ERROR_STOP on

ROLLBACK;
