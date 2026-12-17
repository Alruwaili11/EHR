\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-foundation-a', 'Foundation A', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'FA-1', 'Foundation A Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'foundation-a-user',
    'Foundation A User', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1978-08-12', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1978-08-12', 'active')
RETURNING id AS duplicate_patient_id \gset

INSERT INTO ehr.patient_match_review (
    tenant_id, candidate_patient_a, candidate_patient_b,
    algorithm_version, confidence, rationale_codes, disposition
)
VALUES (
    :'tenant_id', :'patient_id', :'duplicate_patient_id',
    'empi-phase4-test', 0.9200,
    ARRAY['shared-name-pattern', 'shared-birth-date'], 'pending'
)
RETURNING id AS match_review_id \gset

INSERT INTO ehr.empi_match_candidate (
    tenant_id, review_id, patient_id, evidence, score, rank,
    algorithm_version, algorithm_run_id
)
VALUES (
    :'tenant_id', :'match_review_id', :'patient_id',
    '{"birthDate":"same","postalCode":"normalized"}',
    0.9200, 1, 'empi-phase4-test', gen_random_uuid()
);

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.patient_demographic_history (
    tenant_id, patient_id, revision_number, field_name,
    previous_value, new_value, source, changed_by, reason
)
VALUES (
    :'tenant_id', :'patient_id', 1, 'birth_date',
    '{"birthDate":"1978-08-13"}',
    '{"birthDate":"1978-08-12"}',
    'registration', :'principal_id', 'Source-record correction'
);

INSERT INTO ehr.chart_correction_request (
    tenant_id, patient_id, target_resource_type, target_resource_id,
    correction_type, requested_change, reason, requested_by, status
)
VALUES (
    :'tenant_id', :'patient_id', 'Observation',
    gen_random_uuid(), 'clinical',
    '{"interpretation":"normal"}',
    'Corrected interpretation', :'principal_id', 'requested'
);

INSERT INTO ehr.record_amendment (
    tenant_id, patient_id, target_resource_type, target_resource_id,
    amendment_kind, content_sha256, entered_by, status
)
VALUES (
    :'tenant_id', :'patient_id', 'ClinicalNote',
    gen_random_uuid(), 'addendum',
    decode(repeat('01', 32), 'hex'), :'principal_id', 'draft'
);

INSERT INTO ehr.patient_access_request (
    tenant_id, patient_id, requester_principal_id, request_type,
    identity_verified_at, verification_method, due_at, status
)
VALUES (
    :'tenant_id', :'patient_id', :'principal_id', 'download',
    now(), 'two-factor identity proofing',
    now() + interval '30 days', 'received'
);

INSERT INTO ehr.accounting_of_disclosure (
    tenant_id, patient_id, disclosure_purpose, recipient_type,
    recipient_name, disclosure_description, disclosure_category,
    disclosed_at, authorized_exception, clerk_principal_id, status
)
VALUES (
    :'tenant_id', :'patient_id', 'care coordination', 'organization',
    'Receiving provider', 'Transfer of continuity-of-care summary',
    'treatment', now(), false, :'principal_id', 'recorded'
);

DO $$
BEGIN
    BEGIN
        UPDATE ehr.patient_demographic_history
        SET reason = 'unauthorized mutation';
        RAISE EXCEPTION 'demographic history mutation was not denied';
    EXCEPTION
        WHEN insufficient_privilege THEN NULL;
        WHEN raise_exception THEN
            IF SQLERRM <> 'identity and legal-record history is append-only' THEN
                RAISE;
            END IF;
    END;
END
$$;

ROLLBACK;
