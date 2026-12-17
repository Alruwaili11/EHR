BEGIN;

CREATE TABLE ehr.clinical_note (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    note_type text NOT NULL CHECK (
        note_type IN ('soap', 'progress', 'consult', 'procedure',
                      'discharge', 'specialty', 'other')
    ),
    author_id uuid NOT NULL,
    cosigner_id uuid,
    template_id uuid,
    template_version text,
    title text,
    content_ciphertext bytea,
    content_object_uri text,
    content_sha256 bytea NOT NULL,
    copy_forward_source_id uuid,
    copy_paste_detected boolean NOT NULL DEFAULT false,
    copy_paste_metadata jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-cosign', 'signed', 'amended',
                   'entered-in-error', 'superseded')
    ),
    signed_at timestamptz,
    signed_by uuid,
    entered_at timestamptz NOT NULL DEFAULT now(),
    effective_at timestamptz NOT NULL DEFAULT now(),
    version integer NOT NULL DEFAULT 1,
    supersedes_note_id uuid,
    idempotency_key uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, author_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, cosigner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, signed_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, copy_forward_source_id)
        REFERENCES ehr.clinical_note(tenant_id, id),
    FOREIGN KEY (tenant_id, supersedes_note_id)
        REFERENCES ehr.clinical_note(tenant_id, id),
    CHECK (
        status IN ('signed', 'amended', 'entered-in-error')
        OR (signed_at IS NULL AND signed_by IS NULL)
    ),
    CHECK (status NOT IN ('signed', 'amended') OR signed_at IS NOT NULL)
);

CREATE TABLE ehr.clinical_note_revision (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    note_id uuid NOT NULL,
    revision_number integer NOT NULL CHECK (revision_number > 0),
    content_sha256 bytea NOT NULL,
    content_ciphertext bytea,
    content_object_uri text,
    changed_by uuid NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT now(),
    change_reason text,
    revision_type text NOT NULL CHECK (
        revision_type IN ('draft-save', 'copy-forward', 'addendum',
                          'cosign', 'correction', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, note_id, revision_number),
    FOREIGN KEY (tenant_id, note_id) REFERENCES ehr.clinical_note(tenant_id, id),
    FOREIGN KEY (tenant_id, changed_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.note_template (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    note_type text NOT NULL,
    version text NOT NULL,
    schema jsonb NOT NULL DEFAULT '{}',
    content jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'submitted', 'approved', 'active', 'retired')
    ),
    owner_id uuid,
    approver_id uuid,
    effective_from timestamptz,
    effective_to timestamptz,
    approval_at timestamptz,
    approval_reason text,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, code, version),
    FOREIGN KEY (tenant_id, owner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approver_id) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.order_set (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    specialty text,
    version text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'submitted', 'approved', 'active', 'retired')
    ),
    definition jsonb NOT NULL,
    owner_id uuid,
    approver_id uuid,
    effective_from timestamptz,
    effective_to timestamptz,
    approval_at timestamptz,
    approval_reason text,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, code, version),
    FOREIGN KEY (tenant_id, owner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approver_id) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.immunization (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    vaccine_code_system text NOT NULL,
    vaccine_code text NOT NULL,
    vaccine_display text,
    status text NOT NULL CHECK (
        status IN ('completed', 'entered-in-error', 'not-done')
    ),
    occurrence_at timestamptz,
    recorded_at timestamptz NOT NULL DEFAULT now(),
    performer_id uuid,
    lot_number text,
    manufacturer text,
    expiration_date date,
    site_code text,
    route_code text,
    dose_quantity numeric,
    dose_unit_ucum text,
    report_source text NOT NULL,
    registry_status text,
    registry_record_id text,
    data_issues jsonb NOT NULL DEFAULT '[]',
    version integer NOT NULL DEFAULT 1,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, performer_id) REFERENCES ehr.provider(tenant_id, id)
);

CREATE TABLE ehr.advance_directive (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    directive_type text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'inactive', 'entered-in-error')
    ),
    document_id uuid,
    effective_from timestamptz,
    effective_to timestamptz,
    witnessed_by uuid,
    source text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, document_id) REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, witnessed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.code_status (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    status_code text NOT NULL,
    status_display text,
    effective_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    verified_by uuid,
    source_document_id uuid,
    status text NOT NULL CHECK (
        status IN ('proposed', 'active', 'superseded', 'entered-in-error')
    ),
    reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, verified_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, source_document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (expires_at IS NULL OR expires_at >= effective_at)
);

CREATE TABLE ehr.medication_safety_check (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    medication_order_id uuid,
    encounter_id uuid,
    check_type text NOT NULL CHECK (
        check_type IN ('drug-drug', 'drug-allergy', 'duplicate', 'dose-range',
                       'renal', 'pediatric', 'pregnancy', 'interaction',
                       'black-box', 'formulary')
    ),
    severity text NOT NULL CHECK (
        severity IN ('info', 'warning', 'hard-stop')
    ),
    result text NOT NULL CHECK (
        result IN ('no-alert', 'alert', 'overridden', 'cancelled')
    ),
    rule_id text NOT NULL,
    rule_version text NOT NULL,
    evidence jsonb NOT NULL DEFAULT '{}',
    recommendation text,
    override_reason text,
    overridden_by uuid,
    checked_at timestamptz NOT NULL DEFAULT now(),
    correlation_id uuid NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, overridden_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        result <> 'overridden'
        OR (override_reason IS NOT NULL AND overridden_by IS NOT NULL)
    )
);

CREATE TABLE ehr.cds_decision (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    rule_id text NOT NULL,
    rule_version text NOT NULL,
    rule_status text NOT NULL CHECK (
        rule_status IN ('draft', 'approved', 'active', 'retired')
    ),
    feature_type text NOT NULL CHECK (
        feature_type IN ('evidence-based', 'predictive', 'reminder',
                         'order-set', 'workflow')
    ),
    decision text NOT NULL,
    patient_facing boolean NOT NULL DEFAULT false,
    human_review_required boolean NOT NULL DEFAULT false,
    reviewed_by uuid,
    reviewed_at timestamptz,
    override_reason text,
    alert_fatigue_category text,
    evidence jsonb NOT NULL DEFAULT '{}',
    model_id text,
    model_version text,
    prompt_version text,
    source_data_hash bytea,
    correlation_id uuid NOT NULL,
    emitted_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        human_review_required = false
        OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

ALTER TABLE ehr.clinical_note
    ADD CONSTRAINT clinical_note_template_fk
    FOREIGN KEY (tenant_id, template_id)
    REFERENCES ehr.note_template(tenant_id, id);

CREATE INDEX clinical_note_patient_time_idx
    ON ehr.clinical_note(tenant_id, patient_id, entered_at DESC);
CREATE INDEX clinical_note_encounter_idx
    ON ehr.clinical_note(tenant_id, encounter_id, status);
CREATE INDEX clinical_note_revision_idx
    ON ehr.clinical_note_revision(tenant_id, note_id, revision_number DESC);
CREATE INDEX immunization_patient_time_idx
    ON ehr.immunization(tenant_id, patient_id, occurrence_at DESC);
CREATE INDEX advance_directive_patient_status_idx
    ON ehr.advance_directive(tenant_id, patient_id, status);
CREATE INDEX code_status_patient_time_idx
    ON ehr.code_status(tenant_id, patient_id, effective_at DESC);
CREATE INDEX medication_safety_order_idx
    ON ehr.medication_safety_check(
        tenant_id, medication_order_id, checked_at DESC
    );
CREATE INDEX cds_decision_patient_time_idx
    ON ehr.cds_decision(tenant_id, patient_id, emitted_at DESC);

ALTER TABLE ehr.medication_order
    ADD COLUMN IF NOT EXISTS dose_basis text,
    ADD COLUMN IF NOT EXISTS pediatric boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS high_alert boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS verified_weight_kg numeric,
    ADD COLUMN IF NOT EXISTS weight_verified_at timestamptz,
    ADD COLUMN IF NOT EXISTS weight_verifier_id uuid;

ALTER TABLE ehr.medication_order
    ADD CONSTRAINT medication_order_dose_requires_unit_route
    CHECK (
        dose_quantity IS NULL
        OR (dose_unit_ucum IS NOT NULL AND route_code IS NOT NULL)
    ),
    ADD CONSTRAINT medication_order_pediatric_weight
    CHECK (
        pediatric = false
        OR (
            verified_weight_kg IS NOT NULL
            AND verified_weight_kg > 0
            AND weight_verified_at IS NOT NULL
        )
    ),
    ADD CONSTRAINT medication_order_positive_dose
    CHECK (dose_quantity IS NULL OR dose_quantity > 0),
    ADD CONSTRAINT medication_order_weight_verifier_fk
    FOREIGN KEY (tenant_id, weight_verifier_id)
    REFERENCES ehr.principal(tenant_id, id);

ALTER TABLE ehr.immunization
    ADD CONSTRAINT immunization_completed_requires_occurrence
    CHECK (
        status <> 'completed'
        OR (occurrence_at IS NOT NULL AND dose_quantity IS NOT NULL)
    );

CREATE OR REPLACE FUNCTION ehr.prevent_clinical_core_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'signed clinical core history is append-only';
END
$$;

CREATE TRIGGER clinical_note_signed_append_only
BEFORE UPDATE OR DELETE ON ehr.clinical_note
FOR EACH ROW
WHEN (OLD.status IN ('signed', 'amended', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_clinical_core_mutation();

CREATE TRIGGER clinical_note_revision_append_only
BEFORE UPDATE OR DELETE ON ehr.clinical_note_revision
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_clinical_core_mutation();

CREATE TRIGGER medication_safety_check_append_only
BEFORE UPDATE OR DELETE ON ehr.medication_safety_check
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_clinical_core_mutation();

CREATE TRIGGER cds_decision_append_only
BEFORE UPDATE OR DELETE ON ehr.cds_decision
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_clinical_core_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'clinical_note',
        'clinical_note_revision',
        'note_template',
        'order_set',
        'immunization',
        'advance_directive',
        'code_status',
        'medication_safety_check',
        'cds_decision'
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
