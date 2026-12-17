BEGIN;

CREATE TABLE ehr.portal_account (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    principal_id uuid,
    identity_status text NOT NULL CHECK (
        identity_status IN ('pending', 'verified', 'failed',
                            'suspended', 'closed')
    ),
    mfa_required boolean NOT NULL DEFAULT true,
    preferred_language_code text,
    communication_preferences jsonb NOT NULL DEFAULT '{}',
    last_login_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('active', 'locked', 'disabled', 'closed')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.portal_proxy_access (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    proxy_principal_id uuid NOT NULL,
    relationship_type text NOT NULL,
    scope jsonb NOT NULL DEFAULT '{}',
    authority_basis text,
    consent_id uuid,
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    status text NOT NULL CHECK (
        status IN ('pending', 'active', 'expired', 'revoked',
                   'entered-in-error')
    ),
    reviewed_by uuid,
    reviewed_at timestamptz,
    revoked_by uuid,
    revoked_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, proxy_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, consent_id) REFERENCES ehr.consent(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, revoked_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to >= valid_from),
    CHECK (
        status <> 'revoked'
        OR (revoked_by IS NOT NULL AND revoked_at IS NOT NULL)
    )
);

CREATE TABLE ehr.portal_appointment_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    requested_by uuid,
    facility_id uuid,
    provider_id uuid,
    preferred_starts timestamptz[],
    appointment_type text,
    reason text,
    status text NOT NULL CHECK (
        status IN ('requested', 'reviewing', 'offered',
                   'accepted', 'declined', 'cancelled')
    ),
    appointment_id uuid,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, appointment_id)
        REFERENCES ehr.appointment(tenant_id, id)
);

CREATE TABLE ehr.medication_refill_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    medication_order_id uuid,
    medication_statement_id uuid,
    requested_by uuid,
    pharmacy_code text,
    quantity_requested numeric,
    requested_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL CHECK (
        status IN ('requested', 'reviewing', 'approved',
                   'denied', 'sent', 'cancelled')
    ),
    reviewed_by uuid,
    reviewed_at timestamptz,
    decision_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_statement_id)
        REFERENCES ehr.medication_statement(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        medication_order_id IS NOT NULL
        OR medication_statement_id IS NOT NULL
    )
);

CREATE TABLE ehr.portal_export_job (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    requester_principal_id uuid,
    export_format text NOT NULL CHECK (
        export_format IN ('ccda', 'fhir-bundle', 'pdf', 'csv', 'machine-readable')
    ),
    scope jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('requested', 'processing', 'ready', 'failed',
                   'expired', 'cancelled')
    ),
    object_storage_uri text,
    object_sha256 bytea,
    malware_status text NOT NULL DEFAULT 'pending',
    requested_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    expires_at timestamptz,
    identity_verified_at timestamptz,
    destination_receipt text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, requester_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.fhir_access_config (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    fhir_version text NOT NULL,
    us_core_version text,
    uscdi_version text,
    profile_manifest jsonb NOT NULL DEFAULT '{}',
    smart_enabled boolean NOT NULL DEFAULT false,
    patient_access_enabled boolean NOT NULL DEFAULT false,
    status text NOT NULL CHECK (
        status IN ('draft', 'validated', 'active', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    conformance_document_uri text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, fhir_version, us_core_version, uscdi_version),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.smart_client_registration (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    client_id text NOT NULL,
    client_name text NOT NULL,
    launch_uri text,
    redirect_uris text[] NOT NULL DEFAULT '{}',
    requested_scopes text[] NOT NULL DEFAULT '{}',
    allowed_scopes text[] NOT NULL DEFAULT '{}',
    app_type text NOT NULL CHECK (
        app_type IN ('confidential', 'public', 'backend-service')
    ),
    status text NOT NULL CHECK (
        status IN ('pending', 'approved', 'active',
                   'suspended', 'revoked')
    ),
    approved_by uuid,
    approved_at timestamptz,
    certificate_thumbprint text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, client_id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.ccda_document (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    source_document_id uuid,
    template_set text,
    ccda_type text NOT NULL,
    generated_at timestamptz NOT NULL DEFAULT now(),
    validator_version text,
    validation_status text NOT NULL CHECK (
        validation_status IN ('pending', 'valid', 'invalid',
                              'warning', 'failed')
    ),
    validation_errors jsonb NOT NULL DEFAULT '[]',
    object_storage_uri text,
    object_sha256 bytea,
    generated_by_service text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, source_document_id)
        REFERENCES ehr.document(tenant_id, id)
);

CREATE TABLE ehr.exchange_partner (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    partner_name text NOT NULL,
    partner_identifier text NOT NULL,
    exchange_type text NOT NULL CHECK (
        exchange_type IN ('hl7-v2', 'fhir', 'direct', 'xds',
                          'xca', 'ccda', 'payer', 'registry')
    ),
    endpoint_uri text,
    certificate_thumbprint text,
    trust_scope jsonb NOT NULL DEFAULT '{}',
    consent_requirements jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-validation', 'active',
                   'suspended', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, partner_identifier),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.exchange_message (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    partner_id uuid,
    interface_event_id uuid,
    patient_id uuid,
    direction text NOT NULL CHECK (
        direction IN ('inbound', 'outbound')
    ),
    standard text NOT NULL CHECK (
        standard IN ('fhir-r4', 'c-cda', 'hl7-v2',
                     'direct', 'xds', 'xca', 'x12')
    ),
    message_type text,
    payload_hash bytea,
    payload_object_uri text,
    status text NOT NULL CHECK (
        status IN ('received', 'validated', 'accepted', 'failed',
                   'queued', 'sent', 'reconciled', 'replayed')
    ),
    external_message_id text,
    correlation_id uuid NOT NULL,
    idempotency_key uuid,
    replay_of_id uuid,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    error_code text,
    error_message_safe text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, partner_id)
        REFERENCES ehr.exchange_partner(tenant_id, id),
    FOREIGN KEY (tenant_id, interface_event_id)
        REFERENCES ehr.interface_event(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, replay_of_id)
        REFERENCES ehr.exchange_message(tenant_id, id)
);

CREATE TABLE ehr.interface_error_queue (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    exchange_message_id uuid,
    partner_id uuid,
    error_category text NOT NULL,
    error_code text,
    error_message_safe text,
    retry_count integer NOT NULL DEFAULT 0,
    next_retry_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('open', 'retrying', 'resolved',
                   'manual-review', 'quarantined')
    ),
    assigned_to uuid,
    resolved_at timestamptz,
    resolution jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, exchange_message_id)
        REFERENCES ehr.exchange_message(tenant_id, id),
    FOREIGN KEY (tenant_id, partner_id)
        REFERENCES ehr.exchange_partner(tenant_id, id),
    FOREIGN KEY (tenant_id, assigned_to)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.information_blocking_exception (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    request_id text NOT NULL,
    actor_type text NOT NULL,
    exception_category text NOT NULL,
    exception_basis jsonb NOT NULL DEFAULT '{}',
    decision text NOT NULL CHECK (
        decision IN ('allow', 'delay', 'deny', 'alternative-manner')
    ),
    legal_review_required boolean NOT NULL DEFAULT true,
    reviewed_by uuid,
    reviewed_at timestamptz,
    transparency_report_reference text,
    status text NOT NULL CHECK (
        status IN ('open', 'approved', 'denied', 'closed')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, request_id),
    FOREIGN KEY (tenant_id, reviewed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.patient_right_access_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    destination_type text NOT NULL,
    destination_reference text,
    format_requested text,
    identity_verified_at timestamptz,
    received_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('received', 'processing', 'ready',
                   'delivered', 'denied', 'cancelled')
    ),
    exception_id uuid,
    export_job_id uuid,
    completed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, exception_id)
        REFERENCES ehr.information_blocking_exception(tenant_id, id),
    FOREIGN KEY (tenant_id, export_job_id)
        REFERENCES ehr.portal_export_job(tenant_id, id)
);

CREATE INDEX portal_proxy_patient_status_idx
    ON ehr.portal_proxy_access(tenant_id, patient_id, status);
CREATE INDEX portal_export_patient_status_idx
    ON ehr.portal_export_job(tenant_id, patient_id, status);
CREATE INDEX medication_refill_status_idx
    ON ehr.medication_refill_request(tenant_id, patient_id, status);
CREATE INDEX exchange_message_partner_status_idx
    ON ehr.exchange_message(
        tenant_id, partner_id, status, occurred_at
    );
CREATE INDEX exchange_error_status_idx
    ON ehr.interface_error_queue(tenant_id, status, next_retry_at);
CREATE INDEX right_access_due_idx
    ON ehr.patient_right_access_request(tenant_id, status, due_at);

CREATE OR REPLACE FUNCTION ehr.prevent_exchange_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'accepted or replayed exchange records are immutable';
END
$$;

CREATE TRIGGER exchange_message_terminal_append_only
BEFORE UPDATE OR DELETE ON ehr.exchange_message
FOR EACH ROW
WHEN (OLD.status IN ('accepted', 'reconciled', 'replayed'))
EXECUTE FUNCTION ehr.prevent_exchange_mutation();

CREATE TRIGGER right_access_terminal_append_only
BEFORE UPDATE OR DELETE ON ehr.patient_right_access_request
FOR EACH ROW
WHEN (OLD.status IN ('delivered', 'denied', 'cancelled'))
EXECUTE FUNCTION ehr.prevent_exchange_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'portal_account',
        'portal_proxy_access',
        'portal_appointment_request',
        'medication_refill_request',
        'portal_export_job',
        'fhir_access_config',
        'smart_client_registration',
        'ccda_document',
        'exchange_partner',
        'exchange_message',
        'interface_error_queue',
        'information_blocking_exception',
        'patient_right_access_request'
    ]
    LOOP
        EXECUTE format(
            'ALTER TABLE ehr.%I ENABLE ROW LEVEL SECURITY',
            tenant_table
        );
        EXECUTE format(
            'ALTER TABLE ehr.%I FORCE ROW LEVEL SECURITY',
            tenant_table
        );
        EXECUTE format(
            'CREATE POLICY %I ON ehr.%I
             USING (tenant_id = NULLIF(
                 current_setting(''ehr.tenant_id'', true), ''''
             )::uuid)
             WITH CHECK (tenant_id = NULLIF(
                 current_setting(''ehr.tenant_id'', true), ''''
             )::uuid)',
            tenant_table || '_tenant_isolation',
            tenant_table
        );
        EXECUTE format(
            'GRANT SELECT, INSERT, UPDATE ON ehr.%I TO ehr_app',
            tenant_table
        );
    END LOOP;
END
$$;

COMMIT;
