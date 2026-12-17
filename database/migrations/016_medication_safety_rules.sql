BEGIN;

CREATE TABLE ehr.medication_safety_rule_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    rule_key text NOT NULL,
    rule_version text NOT NULL,
    rule_type text NOT NULL CHECK (
        rule_type IN ('drug-drug', 'drug-allergy', 'duplicate',
                      'dose-range', 'renal', 'pediatric',
                      'pregnancy', 'iv-compatibility', 'geriatric',
                      'controlled-substance', 'formulary')
    ),
    display_name text NOT NULL,
    intended_use text NOT NULL,
    source_release text,
    evidence_grade text,
    limitations jsonb NOT NULL DEFAULT '[]',
    applicable_scope jsonb NOT NULL DEFAULT '{}',
    severity text NOT NULL CHECK (
        severity IN ('info', 'warning', 'hard-stop')
    ),
    disposition text NOT NULL CHECK (
        disposition IN ('inform', 'require-confirmation',
                        'block', 'require-cosign')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'suspended', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    clinical_owner_id uuid,
    pharmacy_owner_id uuid,
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, rule_key, rule_version),
    FOREIGN KEY (tenant_id, clinical_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, pharmacy_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.medication_safety_evaluation (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    medication_order_id uuid,
    encounter_id uuid,
    rule_release_id uuid NOT NULL,
    evaluation_type text NOT NULL,
    result text NOT NULL CHECK (
        result IN ('no-alert', 'alert', 'hard-stop',
                   'overridden', 'cancelled', 'error')
    ),
    severity text NOT NULL,
    matched_entities jsonb NOT NULL DEFAULT '[]',
    evidence jsonb NOT NULL DEFAULT '{}',
    recommendation text,
    rule_input_hash bytea,
    evaluated_at timestamptz NOT NULL DEFAULT now(),
    evaluated_by_service text NOT NULL,
    correlation_id uuid NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id)
        REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, rule_release_id)
        REFERENCES ehr.medication_safety_rule_release(tenant_id, id)
);

CREATE TABLE ehr.medication_safety_override (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    evaluation_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    medication_order_id uuid,
    override_reason text NOT NULL,
    override_category text NOT NULL CHECK (
        override_category IN ('clinical-judgment', 'patient-preference',
                              'formulary', 'benefit-outweighs-risk',
                              'data-quality', 'emergency')
    ),
    overridden_by uuid NOT NULL,
    cosigner_id uuid,
    override_status text NOT NULL CHECK (
        override_status IN ('pending-cosign', 'recorded',
                            'reversed', 'entered-in-error')
    ),
    overridden_at timestamptz NOT NULL DEFAULT now(),
    cosigned_at timestamptz,
    reversal_reason text,
    reversed_at timestamptz,
    reversed_by uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, evaluation_id)
        REFERENCES ehr.medication_safety_evaluation(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, overridden_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, cosigner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reversed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        override_status <> 'reversed'
        OR (reversed_at IS NOT NULL
            AND reversed_by IS NOT NULL
            AND reversal_reason IS NOT NULL)
    )
);

CREATE TABLE ehr.medication_safety_test_vector (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    rule_release_id uuid NOT NULL,
    vector_name text NOT NULL,
    vector_kind text NOT NULL CHECK (
        vector_kind IN ('positive', 'negative',
                        'safety-critical', 'boundary')
    ),
    input_payload jsonb NOT NULL DEFAULT '{}',
    expected_result text NOT NULL,
    expected_severity text,
    status text NOT NULL CHECK (
        status IN ('draft', 'validated', 'active', 'retired')
    ),
    evidence_document_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, rule_release_id)
        REFERENCES ehr.medication_safety_rule_release(tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id)
);

CREATE INDEX medication_safety_evaluation_patient_idx
    ON ehr.medication_safety_evaluation(
        tenant_id, patient_id, evaluated_at DESC
    );
CREATE INDEX medication_safety_evaluation_order_idx
    ON ehr.medication_safety_evaluation(
        tenant_id, medication_order_id, evaluated_at DESC
    );
CREATE INDEX medication_safety_rule_status_idx
    ON ehr.medication_safety_rule_release(
        tenant_id, status, rule_type, effective_from
    );
CREATE INDEX medication_safety_override_evaluation_idx
    ON ehr.medication_safety_override(
        tenant_id, evaluation_id, overridden_at
    );

CREATE OR REPLACE FUNCTION ehr.prevent_medication_safety_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'medication safety evaluations and overrides are append-only';
END
$$;

CREATE TRIGGER medication_safety_evaluation_append_only
BEFORE UPDATE OR DELETE ON ehr.medication_safety_evaluation
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_medication_safety_mutation();

CREATE TRIGGER medication_safety_override_append_only
BEFORE UPDATE OR DELETE ON ehr.medication_safety_override
FOR EACH ROW
WHEN (OLD.override_status IN ('recorded', 'reversed', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_medication_safety_mutation();

CREATE OR REPLACE FUNCTION ehr.validate_medication_safety_override()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    evaluation_result text;
    evaluation_severity text;
BEGIN
    SELECT result, severity
    INTO evaluation_result, evaluation_severity
    FROM ehr.medication_safety_evaluation
    WHERE tenant_id = NEW.tenant_id
      AND id = NEW.evaluation_id;

    IF evaluation_result IS NULL THEN
        RAISE EXCEPTION 'safety override requires a valid evaluation';
    END IF;

    IF evaluation_result NOT IN ('alert', 'hard-stop') THEN
        RAISE EXCEPTION 'override requires an alert or hard-stop evaluation';
    END IF;

    IF NEW.override_status = 'recorded'
       AND evaluation_severity = 'hard-stop'
       AND NEW.override_category NOT IN (
           'clinical-judgment', 'emergency'
       )
    THEN
        RAISE EXCEPTION 'hard-stop override requires clinical judgment or emergency';
    END IF;

    RETURN NEW;
END
$$;

CREATE TRIGGER medication_safety_override_validate
BEFORE INSERT ON ehr.medication_safety_override
FOR EACH ROW EXECUTE FUNCTION ehr.validate_medication_safety_override();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'medication_safety_rule_release',
        'medication_safety_evaluation',
        'medication_safety_override',
        'medication_safety_test_vector'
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
