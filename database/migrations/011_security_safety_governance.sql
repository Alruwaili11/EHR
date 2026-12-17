BEGIN;

CREATE TABLE ehr.risk_analysis (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    analysis_name text NOT NULL,
    scope jsonb NOT NULL DEFAULT '{}',
    methodology text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'in-review', 'approved', 'superseded',
                   'expired')
    ),
    risk_owner_id uuid,
    reviewer_id uuid,
    approved_at timestamptz,
    expires_at timestamptz,
    findings jsonb NOT NULL DEFAULT '[]',
    evidence_references jsonb NOT NULL DEFAULT '[]',
    version text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, risk_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewer_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.vendor_agreement (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    vendor_name text NOT NULL,
    vendor_identifier text,
    agreement_type text NOT NULL CHECK (
        agreement_type IN ('baa', 'dpa', 'contract',
                           'processor', 'subprocessor', 'joint-controller')
    ),
    data_categories jsonb NOT NULL DEFAULT '[]',
    residency_requirements jsonb NOT NULL DEFAULT '{}',
    incident_terms jsonb NOT NULL DEFAULT '{}',
    effective_from timestamptz,
    effective_to timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'renewal', 'expired', 'terminated')
    ),
    document_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.access_review (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    review_name text NOT NULL,
    review_scope jsonb NOT NULL DEFAULT '{}',
    reviewer_id uuid,
    status text NOT NULL CHECK (
        status IN ('draft', 'in-progress', 'completed',
                   'overdue', 'cancelled')
    ),
    due_at timestamptz,
    completed_at timestamptz,
    findings jsonb NOT NULL DEFAULT '[]',
    recertification jsonb NOT NULL DEFAULT '[]',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, reviewer_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.security_incident (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    incident_number text NOT NULL,
    incident_type text NOT NULL,
    severity text NOT NULL CHECK (
        severity IN ('low', 'medium', 'high', 'critical')
    ),
    status text NOT NULL CHECK (
        status IN ('reported', 'triage', 'contained', 'investigating',
                   'resolved', 'closed')
    ),
    detected_at timestamptz NOT NULL,
    reported_at timestamptz NOT NULL DEFAULT now(),
    contained_at timestamptz,
    resolved_at timestamptz,
    closed_at timestamptz,
    affected_tenant_ids jsonb NOT NULL DEFAULT '[]',
    affected_patient_count integer,
    affected_data_categories jsonb NOT NULL DEFAULT '[]',
    summary_safe text,
    forensics_reference text,
    incident_owner_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, incident_number),
    FOREIGN KEY (tenant_id, incident_owner_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.breach_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    incident_id uuid NOT NULL,
    assessment_type text NOT NULL,
    jurisdiction text,
    affected_individual_count integer,
    assessment_basis jsonb NOT NULL DEFAULT '{}',
    risk_determination text NOT NULL CHECK (
        risk_determination IN ('pending', 'not-reportable',
                               'reportable', 'requires-legal-review')
    ),
    notification_deadline timestamptz,
    notification_status text NOT NULL CHECK (
        notification_status IN ('not-required', 'pending',
                                'sent', 'failed', 'cancelled')
    ),
    assessment_owner_id uuid,
    completed_at timestamptz,
    legal_review_by uuid,
    legal_review_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, incident_id)
        REFERENCES ehr.security_incident(tenant_id, id),
    FOREIGN KEY (tenant_id, assessment_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, legal_review_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.part2_segment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    consent_id uuid,
    sensitive_category text NOT NULL DEFAULT 'sud',
    segregation_status text NOT NULL CHECK (
        segregation_status IN ('segmented', 'permitted',
                               'redisclosed', 'revoked')
    ),
    redisclosure_notice text,
    redisclosure_document_id uuid,
    effective_from timestamptz,
    effective_to timestamptz,
    status text NOT NULL CHECK (
        status IN ('active', 'expired', 'revoked', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, consent_id) REFERENCES ehr.consent(tenant_id, id),
    FOREIGN KEY (tenant_id, redisclosure_document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.epcs_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    prescriber_id uuid NOT NULL,
    medication_order_id uuid,
    identity_assurance_level text NOT NULL,
    mfa_verified_at timestamptz,
    two_factor_method text,
    signing_certificate_reference text,
    prescribing_action text NOT NULL CHECK (
        prescribing_action IN ('create', 'sign', 'send',
                               'cancel', 'renew', 'revoke')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'signed', 'sent', 'failed',
                   'revoked', 'entered-in-error')
    ),
    occurred_at timestamptz NOT NULL DEFAULT now(),
    pharmacy_reference text,
    audit_correlation_id uuid NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, prescriber_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    CHECK (
        prescribing_action IN ('sign', 'send')
        OR mfa_verified_at IS NOT NULL
    )
);

CREATE TABLE ehr.patient_safety_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    event_category text NOT NULL,
    event_type text NOT NULL,
    severity text NOT NULL CHECK (
        severity IN ('near-miss', 'minor', 'moderate',
                     'major', 'sentinel')
    ),
    occurred_at timestamptz,
    reported_at timestamptz NOT NULL DEFAULT now(),
    reporter_principal_id uuid,
    reporter_anonymous boolean NOT NULL DEFAULT false,
    summary_safe text NOT NULL,
    immediate_actions text,
    status text NOT NULL CHECK (
        status IN ('reported', 'triage', 'review',
                   'action-plan', 'closed')
    ),
    deidentified_for_learning boolean NOT NULL DEFAULT false,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reporter_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.root_cause_analysis (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    safety_event_id uuid NOT NULL,
    rca_status text NOT NULL CHECK (
        rca_status IN ('planned', 'in-progress', 'draft',
                       'approved', 'closed')
    ),
    facilitator_id uuid,
    contributors jsonb NOT NULL DEFAULT '[]',
    causal_factors jsonb NOT NULL DEFAULT '[]',
    action_plan jsonb NOT NULL DEFAULT '[]',
    approved_by uuid,
    approved_at timestamptz,
    closed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, safety_event_id)
        REFERENCES ehr.patient_safety_event(tenant_id, id),
    FOREIGN KEY (tenant_id, facilitator_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.safer_evidence (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    guide_domain text NOT NULL,
    practice_code text NOT NULL,
    practice_title text NOT NULL,
    evidence_grade text NOT NULL,
    evidence jsonb NOT NULL DEFAULT '[]',
    attestation_status text NOT NULL CHECK (
        attestation_status IN ('draft', 'in-review', 'attested', 'expired')
    ),
    attested_by uuid,
    attested_at timestamptz,
    next_review_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, guide_domain, practice_code),
    FOREIGN KEY (tenant_id, attested_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.cds_rule_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    rule_id text NOT NULL,
    rule_version text NOT NULL,
    feature_type text NOT NULL,
    intended_use text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'suspended', 'retired')
    ),
    device_boundary text NOT NULL CHECK (
        device_boundary IN ('non-device-cds-assessment',
                            'device-function-assessment',
                            'not-assessed', 'other-regulatory-review')
    ),
    legal_owner_id uuid,
    clinical_owner_id uuid,
    safety_owner_id uuid,
    approved_by uuid,
    approved_at timestamptz,
    effective_from timestamptz,
    effective_to timestamptz,
    limitations jsonb NOT NULL DEFAULT '[]',
    evidence jsonb NOT NULL DEFAULT '[]',
    alert_fatigue_thresholds jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, rule_id, rule_version),
    FOREIGN KEY (tenant_id, legal_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, clinical_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, safety_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.ai_model_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    model_id text NOT NULL,
    model_version text NOT NULL,
    prompt_version text,
    feature_type text NOT NULL,
    intended_use text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'evaluated', 'approved',
                   'active', 'suspended', 'retired')
    ),
    device_boundary text NOT NULL,
    training_documentation_uri text,
    bias_evaluation jsonb NOT NULL DEFAULT '{}',
    safety_evaluation jsonb NOT NULL DEFAULT '{}',
    phi_redaction_policy text,
    human_review_required boolean NOT NULL DEFAULT true,
    approved_by uuid,
    approved_at timestamptz,
    effective_from timestamptz,
    effective_to timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, model_id, model_version, prompt_version),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.ai_generated_output (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    model_release_id uuid NOT NULL,
    source_resource_ids jsonb NOT NULL DEFAULT '[]',
    source_data_hash bytea,
    output_status text NOT NULL CHECK (
        output_status IN ('draft', 'pending-review', 'accepted',
                          'edited', 'rejected', 'entered-in-error')
    ),
    reviewed_by uuid,
    reviewed_at timestamptz,
    clinically_significant_flag boolean NOT NULL DEFAULT false,
    omission_evidence jsonb NOT NULL DEFAULT '{}',
    hallucination_evidence jsonb NOT NULL DEFAULT '{}',
    redaction_audit jsonb NOT NULL DEFAULT '{}',
    correlation_id uuid NOT NULL,
    emitted_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, model_release_id)
        REFERENCES ehr.ai_model_release(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        clinically_significant_flag = false
        OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

CREATE INDEX risk_analysis_status_idx
    ON ehr.risk_analysis(tenant_id, status, expires_at);
CREATE INDEX security_incident_status_idx
    ON ehr.security_incident(tenant_id, status, detected_at);
CREATE INDEX breach_assessment_status_idx
    ON ehr.breach_assessment(tenant_id, risk_determination, notification_status);
CREATE INDEX part2_segment_patient_status_idx
    ON ehr.part2_segment(tenant_id, patient_id, status);
CREATE INDEX epcs_event_patient_idx
    ON ehr.epcs_event(tenant_id, patient_id, occurred_at);
CREATE INDEX safety_event_status_idx
    ON ehr.patient_safety_event(tenant_id, status, reported_at);
CREATE INDEX safer_evidence_review_idx
    ON ehr.safer_evidence(tenant_id, next_review_at);
CREATE INDEX cds_release_status_idx
    ON ehr.cds_rule_release(tenant_id, rule_id, status);
CREATE INDEX ai_output_review_idx
    ON ehr.ai_generated_output(
        tenant_id, clinically_significant_flag, output_status
    );

CREATE OR REPLACE FUNCTION ehr.prevent_governance_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'closed governance and safety records are immutable';
END
$$;

CREATE TRIGGER breach_assessment_append_only
BEFORE UPDATE OR DELETE ON ehr.breach_assessment
FOR EACH ROW
WHEN (OLD.risk_determination IN ('not-reportable', 'reportable'))
EXECUTE FUNCTION ehr.prevent_governance_mutation();

CREATE TRIGGER patient_safety_event_closed_append_only
BEFORE UPDATE OR DELETE ON ehr.patient_safety_event
FOR EACH ROW
WHEN (OLD.status = 'closed')
EXECUTE FUNCTION ehr.prevent_governance_mutation();

CREATE TRIGGER ai_output_reviewed_append_only
BEFORE UPDATE OR DELETE ON ehr.ai_generated_output
FOR EACH ROW
WHEN (OLD.output_status IN ('accepted', 'edited', 'rejected', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_governance_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'risk_analysis',
        'vendor_agreement',
        'access_review',
        'security_incident',
        'breach_assessment',
        'part2_segment',
        'epcs_event',
        'patient_safety_event',
        'root_cause_analysis',
        'safer_evidence',
        'cds_rule_release',
        'ai_model_release',
        'ai_generated_output'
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
