BEGIN;

CREATE TABLE ehr.nursing_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    assessment_type text NOT NULL CHECK (
        assessment_type IN ('admission', 'initial', 'shift', 'focused',
                            'reassessment', 'discharge')
    ),
    body_system text,
    findings jsonb NOT NULL DEFAULT '{}',
    score_snapshot jsonb NOT NULL DEFAULT '{}',
    signed_by uuid,
    signed_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-cosign', 'signed', 'entered-in-error')
    ),
    due_at timestamptz,
    completed_at timestamptz,
    version integer NOT NULL DEFAULT 1,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, signed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (status <> 'signed' OR (signed_by IS NOT NULL AND signed_at IS NOT NULL))
);

CREATE TABLE ehr.risk_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    instrument text NOT NULL,
    instrument_version text NOT NULL,
    score numeric,
    risk_level text,
    responses jsonb NOT NULL DEFAULT '{}',
    reassessment_due_at timestamptz,
    escalation_required boolean NOT NULL DEFAULT false,
    escalated_at timestamptz,
    escalated_to uuid,
    assessed_by uuid NOT NULL,
    assessed_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL CHECK (
        status IN ('draft', 'final', 'amended', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, escalated_to) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, assessed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        escalation_required = false
        OR (escalated_at IS NOT NULL AND escalated_to IS NOT NULL)
    )
);

CREATE TABLE ehr.care_plan (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    nursing_diagnosis text,
    goal text NOT NULL,
    interventions jsonb NOT NULL DEFAULT '[]',
    evaluation text,
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'on-hold', 'completed',
                   'revised', 'entered-in-error')
    ),
    owner_id uuid,
    target_at timestamptz,
    completed_at timestamptz,
    revision_of uuid,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, owner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, revision_of) REFERENCES ehr.care_plan(tenant_id, id)
);

CREATE TABLE ehr.nursing_note (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    note_type text NOT NULL CHECK (
        note_type IN ('progress', 'shift-summary', 'focused', 'handoff',
                      'admission', 'discharge', 'late-entry')
    ),
    content_ciphertext bytea,
    content_object_uri text,
    content_sha256 bytea NOT NULL,
    signed_by uuid,
    signed_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'signed', 'addendum', 'entered-in-error')
    ),
    supersedes_note_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, signed_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, supersedes_note_id)
        REFERENCES ehr.nursing_note(tenant_id, id),
    CHECK (status <> 'signed' OR (signed_by IS NOT NULL AND signed_at IS NOT NULL))
);

CREATE TABLE ehr.mar_administration (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    medication_order_id uuid NOT NULL,
    scheduled_at timestamptz,
    administered_at timestamptz,
    outcome text NOT NULL CHECK (
        outcome IN ('scheduled', 'administered', 'held', 'refused',
                    'missed', 'late', 'cancelled')
    ),
    administered_by uuid,
    witness_id uuid,
    barcode_used boolean NOT NULL DEFAULT false,
    barcode_payload_hash bytea,
    right_patient_verified boolean NOT NULL DEFAULT false,
    right_medication_verified boolean NOT NULL DEFAULT false,
    right_dose_verified boolean NOT NULL DEFAULT false,
    right_route_verified boolean NOT NULL DEFAULT false,
    right_time_verified boolean NOT NULL DEFAULT false,
    site text,
    route text,
    dose_actual_quantity numeric,
    dose_actual_unit_ucum text,
    reason text,
    prn_effectiveness jsonb,
    correction_of_id uuid,
    status text NOT NULL CHECK (
        status IN ('pending', 'recorded', 'corrected', 'entered-in-error')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, administered_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, witness_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, correction_of_id)
        REFERENCES ehr.mar_administration(tenant_id, id),
    CHECK (
        outcome <> 'administered'
        OR (
            administered_at IS NOT NULL
            AND administered_by IS NOT NULL
            AND right_patient_verified
            AND right_medication_verified
            AND right_dose_verified
            AND right_route_verified
            AND right_time_verified
        )
    )
);

CREATE TABLE ehr.intake_output (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    record_type text NOT NULL CHECK (record_type IN ('intake', 'output')),
    category text NOT NULL,
    quantity numeric NOT NULL CHECK (quantity >= 0),
    unit_ucum text NOT NULL,
    observed_at timestamptz NOT NULL,
    recorded_by uuid NOT NULL,
    status text NOT NULL CHECK (
        status IN ('recorded', 'amended', 'entered-in-error')
    ),
    correction_of_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, correction_of_id)
        REFERENCES ehr.intake_output(tenant_id, id)
);

CREATE TABLE ehr.nursing_weight (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    weight_quantity numeric NOT NULL CHECK (weight_quantity > 0),
    weight_unit_ucum text NOT NULL,
    measured_at timestamptz NOT NULL,
    measured_by uuid,
    scale_id text,
    source text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('recorded', 'amended', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, measured_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.wound_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    wound_type text,
    anatomic_location text,
    laterality text,
    measurements jsonb NOT NULL DEFAULT '{}',
    tissue_type text,
    exudate text,
    infection_status text,
    photo_document_id uuid,
    assessed_by uuid NOT NULL,
    assessed_at timestamptz NOT NULL DEFAULT now(),
    next_assessment_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('active', 'healing', 'resolved', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, photo_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, assessed_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.nursing_handoff (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    from_principal_id uuid NOT NULL,
    to_principal_id uuid,
    shift_from timestamptz,
    shift_to timestamptz,
    situation text NOT NULL,
    background text,
    assessment text,
    recommendation text,
    escalations jsonb NOT NULL DEFAULT '[]',
    readback_by uuid,
    readback_at timestamptz,
    handoff_status text NOT NULL CHECK (
        handoff_status IN ('draft', 'pending-readback', 'accepted',
                           'completed', 'cancelled')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, from_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, to_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, readback_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        handoff_status NOT IN ('accepted', 'completed')
        OR (readback_by IS NOT NULL AND readback_at IS NOT NULL)
    )
);

CREATE TABLE ehr.nursing_education_record (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    topic text NOT NULL,
    method text,
    language_code text,
    interpreter_used boolean NOT NULL DEFAULT false,
    teach_back_used boolean NOT NULL DEFAULT false,
    teach_back_result text,
    barriers jsonb NOT NULL DEFAULT '[]',
    education_status text NOT NULL CHECK (
        education_status IN ('planned', 'provided', 'declined',
                             'barrier', 'completed')
    ),
    educator_id uuid NOT NULL,
    provided_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, educator_id) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.nursing_discharge_plan (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    plan_status text NOT NULL CHECK (
        plan_status IN ('draft', 'active', 'on-hold', 'completed',
                        'cancelled')
    ),
    estimated_discharge_at timestamptz,
    disposition text,
    safety_needs jsonb NOT NULL DEFAULT '[]',
    referrals jsonb NOT NULL DEFAULT '[]',
    medication_reconciliation_id uuid,
    follow_up_required boolean NOT NULL DEFAULT false,
    follow_up_at timestamptz,
    patient_education_completed boolean NOT NULL DEFAULT false,
    barriers jsonb NOT NULL DEFAULT '[]',
    owner_id uuid,
    updated_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_reconciliation_id)
        REFERENCES ehr.medication_reconciliation(tenant_id, id),
    FOREIGN KEY (tenant_id, owner_id) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        follow_up_required = false
        OR follow_up_at IS NOT NULL
    )
);

CREATE TABLE ehr.nursing_task (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    location_id uuid,
    task_type text NOT NULL,
    priority text NOT NULL CHECK (
        priority IN ('routine', 'urgent', 'stat', 'timed')
    ),
    due_at timestamptz,
    assigned_to uuid,
    status text NOT NULL CHECK (
        status IN ('pending', 'in-progress', 'completed', 'declined',
                   'cancelled', 'entered-in-error')
    ),
    acuity integer CHECK (acuity BETWEEN 1 AND 5),
    workload_minutes integer CHECK (workload_minutes >= 0),
    completed_at timestamptz,
    completed_by uuid,
    result jsonb NOT NULL DEFAULT '{}',
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, assigned_to) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, completed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'completed'
        OR (completed_at IS NOT NULL AND completed_by IS NOT NULL)
    )
);

CREATE TABLE ehr.device_line (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    device_type text NOT NULL,
    device_name text,
    anatomic_location text,
    inserted_at timestamptz,
    removed_at timestamptz,
    insertion_attempts integer CHECK (insertion_attempts > 0),
    aseptic_technique text,
    maintenance_schedule jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('planned', 'inserted', 'in-use', 'malfunction',
                   'removed', 'entered-in-error')
    ),
    inserted_by uuid,
    removed_by uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, inserted_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, removed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (removed_at IS NULL OR inserted_at IS NULL OR removed_at >= inserted_at)
);

CREATE TABLE ehr.isolation_precaution (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    precaution_type text NOT NULL,
    pathogen text,
    started_at timestamptz NOT NULL DEFAULT now(),
    ended_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('active', 'ended', 'entered-in-error')
    ),
    ordered_by uuid,
    ended_by uuid,
    reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, ordered_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, ended_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.restraint_episode (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    restraint_type text NOT NULL,
    indication text NOT NULL,
    ordered_by uuid,
    placed_by uuid,
    started_at timestamptz,
    released_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('proposed', 'active', 'released', 'discontinued',
                   'entered-in-error')
    ),
    monitoring_schedule jsonb NOT NULL DEFAULT '{}',
    assessment jsonb NOT NULL DEFAULT '{}',
    release_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, ordered_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, placed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (released_at IS NULL OR started_at IS NULL OR released_at >= started_at)
);

CREATE INDEX nursing_assessment_patient_time_idx
    ON ehr.nursing_assessment(tenant_id, patient_id, created_at DESC);
CREATE INDEX risk_assessment_patient_due_idx
    ON ehr.risk_assessment(tenant_id, patient_id, reassessment_due_at);
CREATE INDEX care_plan_patient_status_idx
    ON ehr.care_plan(tenant_id, patient_id, status);
CREATE INDEX nursing_note_patient_time_idx
    ON ehr.nursing_note(tenant_id, patient_id, created_at DESC);
CREATE INDEX mar_patient_scheduled_idx
    ON ehr.mar_administration(tenant_id, patient_id, scheduled_at);
CREATE INDEX mar_order_time_idx
    ON ehr.mar_administration(tenant_id, medication_order_id, administered_at);
CREATE INDEX io_patient_observed_idx
    ON ehr.intake_output(tenant_id, patient_id, observed_at DESC);
CREATE INDEX nursing_weight_patient_time_idx
    ON ehr.nursing_weight(tenant_id, patient_id, measured_at DESC);
CREATE INDEX wound_patient_status_idx
    ON ehr.wound_assessment(tenant_id, patient_id, status);
CREATE INDEX handoff_patient_status_idx
    ON ehr.nursing_handoff(tenant_id, patient_id, handoff_status);
CREATE INDEX discharge_plan_patient_status_idx
    ON ehr.nursing_discharge_plan(tenant_id, patient_id, plan_status);
CREATE INDEX nursing_task_due_idx
    ON ehr.nursing_task(tenant_id, status, due_at);
CREATE INDEX device_line_patient_status_idx
    ON ehr.device_line(tenant_id, patient_id, status);
CREATE INDEX isolation_patient_status_idx
    ON ehr.isolation_precaution(tenant_id, patient_id, status);
CREATE INDEX restraint_patient_status_idx
    ON ehr.restraint_episode(tenant_id, patient_id, status);

CREATE OR REPLACE FUNCTION ehr.prevent_nursing_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'signed nursing records and MAR outcomes are immutable';
END
$$;

CREATE TRIGGER nursing_note_signed_append_only
BEFORE UPDATE OR DELETE ON ehr.nursing_note
FOR EACH ROW
WHEN (OLD.status IN ('signed', 'addendum', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_nursing_mutation();

CREATE TRIGGER mar_outcome_append_only
BEFORE UPDATE OR DELETE ON ehr.mar_administration
FOR EACH ROW
WHEN (OLD.status IN ('recorded', 'corrected', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_nursing_mutation();

CREATE TRIGGER risk_assessment_append_only
BEFORE UPDATE OR DELETE ON ehr.risk_assessment
FOR EACH ROW
WHEN (OLD.status IN ('final', 'amended', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_nursing_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'nursing_assessment',
        'risk_assessment',
        'care_plan',
        'nursing_note',
        'mar_administration',
        'intake_output',
        'nursing_weight',
        'wound_assessment',
        'nursing_handoff',
        'nursing_education_record',
        'nursing_discharge_plan',
        'nursing_task',
        'device_line',
        'isolation_precaution',
        'restraint_episode'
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
