\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-portal-ij', 'Portal IJ', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'IJ-1', 'Portal Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'portal-user',
    'Portal User', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.provider (
    tenant_id, principal_id, npi, display_name, status
)
VALUES (
    :'tenant_id', :'principal_id', '4455667788',
    'Portal Provider', 'active'
)
RETURNING id AS provider_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1982-07-18', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id', 'ambulatory',
    'in-progress', now()
)
RETURNING id AS encounter_id \gset

INSERT INTO ehr.medication_order (
    tenant_id, patient_id, encounter_id, prescriber_id,
    medication_code_system, medication_code, medication_display,
    dose_quantity, dose_unit_ucum, route_code, priority, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', :'provider_id',
    'http://www.nlm.nih.gov/research/umls/rxnorm',
    '860975', 'Portal medication',
    10, 'mg', 'oral', 'routine', 'active'
)
RETURNING id AS medication_order_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.portal_account (
    tenant_id, patient_id, principal_id, identity_status,
    mfa_required, preferred_language_code, status
)
VALUES (
    :'tenant_id', :'patient_id', :'principal_id', 'verified',
    true, 'en', 'active'
);

INSERT INTO ehr.portal_proxy_access (
    tenant_id, patient_id, proxy_principal_id,
    relationship_type, scope, authority_basis,
    valid_from, valid_to, status, reviewed_by
)
VALUES (
    :'tenant_id', :'patient_id', :'principal_id',
    'caregiver', '{"record":"read","appointment":"request"}',
    'verified-relationship', now(), now() + interval '1 year',
    'active', :'principal_id'
);

INSERT INTO ehr.portal_appointment_request (
    tenant_id, patient_id, requested_by, facility_id,
    provider_id, preferred_starts, appointment_type,
    reason, status
)
VALUES (
    :'tenant_id', :'patient_id', :'principal_id', :'facility_id',
    :'provider_id',
    ARRAY[now() + interval '1 day', now() + interval '2 days'],
    'follow-up', 'Patient requested follow-up', 'requested'
);

INSERT INTO ehr.medication_refill_request (
    tenant_id, patient_id, medication_order_id,
    requested_by, pharmacy_code, quantity_requested,
    status
)
VALUES (
    :'tenant_id', :'patient_id', :'medication_order_id',
    :'principal_id', 'PHARM-TEST', 30, 'requested'
);

INSERT INTO ehr.portal_export_job (
    tenant_id, patient_id, requester_principal_id,
    export_format, scope, status, identity_verified_at
)
VALUES (
    :'tenant_id', :'patient_id', :'principal_id',
    'fhir-bundle', '{"period":"all"}', 'requested', now()
)
RETURNING id AS export_job_id \gset

INSERT INTO ehr.fhir_access_config (
    tenant_id, fhir_version, us_core_version, uscdi_version,
    smart_enabled, patient_access_enabled, status
)
VALUES (
    :'tenant_id', '4.0.1', '6.1.0', 'v7',
    true, true, 'active'
);

INSERT INTO ehr.smart_client_registration (
    tenant_id, client_id, client_name, redirect_uris,
    requested_scopes, allowed_scopes, app_type, status
)
VALUES (
    :'tenant_id', 'smart-test', 'SMART Test',
    ARRAY['https://app.example.test/callback'],
    ARRAY['patient/*.read'], ARRAY['patient/*.read'],
    'confidential', 'active'
);

INSERT INTO ehr.ccda_document (
    tenant_id, patient_id, encounter_id, ccda_type,
    validator_version, validation_status, validation_errors,
    generated_by_service
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'CCD', 'test-validator-1', 'valid', '[]', 'ccda-generator'
);

INSERT INTO ehr.exchange_partner (
    tenant_id, partner_name, partner_identifier,
    exchange_type, endpoint_uri, trust_scope,
    status
)
VALUES (
    :'tenant_id', 'Test HIE', 'HIE-TEST',
    'fhir', 'https://hie.example.test/fhir',
    '{"tenant":"isolated"}', 'active'
)
RETURNING id AS partner_id \gset

INSERT INTO ehr.exchange_message (
    tenant_id, partner_id, patient_id, direction,
    standard, message_type, payload_hash, status,
    external_message_id, correlation_id
)
VALUES (
    :'tenant_id', :'partner_id', :'patient_id', 'outbound',
    'fhir-r4', 'Bundle', decode(repeat('20', 32), 'hex'),
    'sent', 'EXT-MESSAGE-1', gen_random_uuid()
)
RETURNING id AS exchange_message_id \gset

INSERT INTO ehr.interface_error_queue (
    tenant_id, exchange_message_id, partner_id,
    error_category, error_code, retry_count,
    status
)
VALUES (
    :'tenant_id', :'exchange_message_id', :'partner_id',
    'temporary-network', 'NET-001', 1, 'open'
);

INSERT INTO ehr.patient_right_access_request (
    tenant_id, patient_id, destination_type,
    destination_reference, format_requested,
    identity_verified_at, due_at, status,
    export_job_id
)
VALUES (
    :'tenant_id', :'patient_id', 'app',
    'https://app.example.test', 'FHIR',
    now(), now() + interval '30 days', 'ready',
    :'export_job_id'
);

UPDATE ehr.exchange_message
SET status = 'reconciled'
WHERE id = :'exchange_message_id';

\set ON_ERROR_STOP off
SAVEPOINT reconciled_exchange_mutation;
UPDATE ehr.exchange_message
SET external_message_id = 'UNAUTHORIZED-CHANGE'
WHERE id = :'exchange_message_id';
ROLLBACK TO SAVEPOINT reconciled_exchange_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
