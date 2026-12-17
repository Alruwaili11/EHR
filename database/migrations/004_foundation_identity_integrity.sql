BEGIN;

CREATE TABLE ehr.patient_demographic_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    revision_number integer NOT NULL,
    field_name text NOT NULL,
    previous_value jsonb,
    new_value jsonb,
    source text NOT NULL,
    changed_by uuid,
    changed_at timestamptz NOT NULL DEFAULT now(),
    reason text,
    correlation_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, patient_id, revision_number, field_name),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, changed_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.empi_match_candidate (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    review_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    evidence jsonb NOT NULL DEFAULT '{}',
    score numeric(5,4) NOT NULL CHECK (score BETWEEN 0 AND 1),
    rank integer NOT NULL CHECK (rank > 0),
    algorithm_version text NOT NULL,
    algorithm_run_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, review_id)
        REFERENCES ehr.patient_match_review(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    UNIQUE (tenant_id, review_id, patient_id)
);

ALTER TABLE ehr.patient_merge_event
    ADD COLUMN IF NOT EXISTS match_review_id uuid,
    ADD COLUMN IF NOT EXISTS snapshot_sha256 bytea,
    ADD COLUMN IF NOT EXISTS merge_justification text,
    ADD COLUMN IF NOT EXISTS execute_at timestamptz;

ALTER TABLE ehr.patient_merge_event
    ADD CONSTRAINT patient_merge_match_review_fk
    FOREIGN KEY (tenant_id, match_review_id)
    REFERENCES ehr.patient_match_review(tenant_id, id);

CREATE TABLE ehr.chart_correction_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    target_resource_type text NOT NULL,
    target_resource_id uuid NOT NULL,
    correction_type text NOT NULL CHECK (
        correction_type IN ('demographic', 'clinical', 'billing', 'administrative')
    ),
    requested_change jsonb NOT NULL,
    current_value_sha256 bytea,
    reason text NOT NULL,
    requested_by uuid NOT NULL,
    requested_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL CHECK (
        status IN ('requested', 'in-review', 'approved', 'denied',
                   'implemented', 'cancelled')
    ),
    reviewer_id uuid,
    reviewed_at timestamptz,
    review_reason text,
    implemented_at timestamptz,
    implemented_by uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewer_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, implemented_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'implemented'
        OR (implemented_at IS NOT NULL AND implemented_by IS NOT NULL)
    ),
    CHECK (
        status NOT IN ('approved', 'denied', 'implemented')
        OR (reviewer_id IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

CREATE TABLE ehr.record_amendment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    target_resource_type text NOT NULL,
    target_resource_id uuid NOT NULL,
    amendment_kind text NOT NULL CHECK (
        amendment_kind IN ('addendum', 'correction', 'entered-in-error',
                           'late-entry', 'legal-record')
    ),
    content_ciphertext bytea,
    content_object_uri text,
    content_sha256 bytea NOT NULL,
    supersedes_amendment_id uuid,
    entered_by uuid NOT NULL,
    entered_at timestamptz NOT NULL DEFAULT now(),
    cosigner_id uuid,
    cosigned_at timestamptz,
    effective_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-cosign', 'signed', 'entered-in-error', 'superseded')
    ),
    reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, entered_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, cosigner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, supersedes_amendment_id)
        REFERENCES ehr.record_amendment(tenant_id, id),
    CHECK (
        status <> 'pending-cosign'
        OR (cosigner_id IS NOT NULL AND cosigned_at IS NULL)
    )
);

CREATE TABLE ehr.legal_medical_record_scope (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid,
    name text NOT NULL,
    resource_types text[] NOT NULL,
    inclusive_rules jsonb NOT NULL DEFAULT '{}',
    exclusive_rules jsonb NOT NULL DEFAULT '{}',
    effective_from timestamptz NOT NULL,
    effective_to timestamptz,
    policy_version text NOT NULL,
    approved_by uuid,
    approved_at timestamptz,
    status text NOT NULL CHECK (status IN ('draft', 'active', 'retired')),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.patient_access_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    requester_principal_id uuid,
    request_type text NOT NULL CHECK (
        request_type IN ('copy', 'download', 'electronic-transmission',
                         'correction', 'restriction', 'accounting')
    ),
    destination jsonb,
    identity_verified_at timestamptz,
    verification_method text,
    received_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('received', 'identity-review', 'processing', 'completed',
                   'denied', 'cancelled')
    ),
    decision_reason text,
    completed_at timestamptz,
    fee_assessment jsonb,
    correlation_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, requester_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'completed'
        OR completed_at IS NOT NULL
    )
);

CREATE TABLE ehr.accounting_of_disclosure (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    disclosure_purpose text NOT NULL,
    recipient_type text NOT NULL,
    recipient_name text,
    recipient_address text,
    disclosure_description text NOT NULL,
    disclosure_category text NOT NULL,
    disclosed_at timestamptz NOT NULL,
    authorized_exception boolean NOT NULL DEFAULT false,
    authorization_document_id uuid,
    clerk_principal_id uuid,
    status text NOT NULL CHECK (
        status IN ('recorded', 'amended', 'entered-in-error')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, authorization_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, clerk_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE INDEX patient_demographic_history_patient_idx
    ON ehr.patient_demographic_history(tenant_id, patient_id, changed_at DESC);
CREATE INDEX empi_match_candidate_review_idx
    ON ehr.empi_match_candidate(tenant_id, review_id, rank);
CREATE INDEX chart_correction_status_idx
    ON ehr.chart_correction_request(tenant_id, status, requested_at);
CREATE INDEX record_amendment_target_idx
    ON ehr.record_amendment(
        tenant_id, target_resource_type, target_resource_id, effective_at
    );
CREATE INDEX patient_access_request_status_idx
    ON ehr.patient_access_request(tenant_id, status, due_at);
CREATE INDEX accounting_disclosure_patient_idx
    ON ehr.accounting_of_disclosure(tenant_id, patient_id, disclosed_at DESC);

CREATE OR REPLACE FUNCTION ehr.prevent_module_a_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'identity and legal-record history is append-only';
END
$$;

CREATE TRIGGER patient_demographic_history_append_only
BEFORE UPDATE OR DELETE ON ehr.patient_demographic_history
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_module_a_mutation();

CREATE TRIGGER empi_match_candidate_append_only
BEFORE UPDATE OR DELETE ON ehr.empi_match_candidate
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_module_a_mutation();

CREATE TRIGGER accounting_disclosure_append_only
BEFORE UPDATE OR DELETE ON ehr.accounting_of_disclosure
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_module_a_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'patient_demographic_history',
        'empi_match_candidate',
        'chart_correction_request',
        'record_amendment',
        'legal_medical_record_scope',
        'patient_access_request',
        'accounting_of_disclosure'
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
