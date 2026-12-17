BEGIN;

CREATE TABLE ehr.specialty_episode (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    specialty_type text NOT NULL CHECK (
        specialty_type IN ('ed', 'perioperative', 'obstetrics', 'pediatrics',
                           'behavioral-health', 'dental', 'ltpac', 'rehabilitation',
                           'hospice', 'home-health', 'telehealth')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'on-hold', 'completed', 'cancelled',
                   'entered-in-error')
    ),
    started_at timestamptz,
    ended_at timestamptz,
    configuration_version text NOT NULL,
    metadata jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    CHECK (ended_at IS NULL OR started_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.ed_tracking_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid NOT NULL,
    event_type text NOT NULL CHECK (
        event_type IN ('triage', 'reassessment', 'roomed', 'awaiting-provider',
                       'diagnostic', 'disposition', 'departed', 'cancelled')
    ),
    acuity integer CHECK (acuity BETWEEN 1 AND 5),
    triage_data jsonb NOT NULL DEFAULT '{}',
    disposition text,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    provisional_identity boolean NOT NULL DEFAULT false,
    identity_reconciled_at timestamptz,
    recorded_by uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        provisional_identity = false
        OR identity_reconciled_at IS NULL
        OR identity_reconciled_at >= occurred_at
    )
);

CREATE TABLE ehr.perioperative_case (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    procedure_code text,
    procedure_display text,
    case_status text NOT NULL CHECK (
        case_status IN ('scheduled', 'pre-op', 'intra-op', 'pacu',
                        'completed', 'cancelled')
    ),
    scheduled_at timestamptz,
    started_at timestamptz,
    ended_at timestamptz,
    surgeon_id uuid,
    anesthesia_id uuid,
    implant_devices jsonb NOT NULL DEFAULT '[]',
    specimen_chain jsonb NOT NULL DEFAULT '[]',
    checklist jsonb NOT NULL DEFAULT '{}',
    checklist_signed_at timestamptz,
    pacu_disposition jsonb,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, surgeon_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, anesthesia_id) REFERENCES ehr.provider(tenant_id, id),
    CHECK (ended_at IS NULL OR started_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.pregnancy_episode (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    estimated_delivery_date date,
    gravidity integer CHECK (gravidity >= 0),
    parity integer CHECK (parity >= 0),
    risk_factors jsonb NOT NULL DEFAULT '[]',
    fetal_assessments jsonb NOT NULL DEFAULT '[]',
    labor_events jsonb NOT NULL DEFAULT '[]',
    delivery_data jsonb NOT NULL DEFAULT '{}',
    newborn_patient_id uuid,
    postpartum_status text,
    status text NOT NULL CHECK (
        status IN ('active', 'delivered', 'postpartum', 'ended',
                   'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, newborn_patient_id)
        REFERENCES ehr.patient(tenant_id, id)
);

CREATE TABLE ehr.pediatric_profile (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    guardian_authority jsonb NOT NULL DEFAULT '[]',
    growth_chart_standard text,
    growth_chart_release text,
    percentile_method text,
    confidentiality_category text,
    dose_policy_version text,
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'entered-in-error')),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, patient_id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id)
);

CREATE TABLE ehr.behavioral_health_episode (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    episode_type text NOT NULL,
    note_format text NOT NULL CHECK (
        note_format IN ('DAP', 'BIRP', 'GIRP', 'SOAP', 'progress')
    ),
    psychotherapy_segmented boolean NOT NULL DEFAULT false,
    part2_record boolean NOT NULL DEFAULT false,
    consent_id uuid,
    redisclosure_notice_document_id uuid,
    group_session boolean NOT NULL DEFAULT false,
    screening jsonb NOT NULL DEFAULT '{}',
    care_coordination jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('active', 'on-hold', 'completed', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, consent_id) REFERENCES ehr.consent(tenant_id, id),
    FOREIGN KEY (tenant_id, redisclosure_notice_document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (
        part2_record = false
        OR consent_id IS NOT NULL
    )
);

CREATE TABLE ehr.dental_anatomy_finding (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    tooth_number text,
    surface text,
    anatomy_code text,
    finding_code text,
    procedure_code text,
    periodontal_measurement jsonb,
    status text NOT NULL CHECK (
        status IN ('planned', 'present', 'absent', 'completed',
                   'entered-in-error')
    ),
    diagnostic_image_document_id uuid,
    recorded_by uuid,
    recorded_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, diagnostic_image_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        tooth_number IS NOT NULL
        OR anatomy_code IS NOT NULL
    )
);

CREATE TABLE ehr.dental_treatment_plan (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    phase text,
    procedures jsonb NOT NULL DEFAULT '[]',
    total_estimate numeric,
    status text NOT NULL CHECK (
        status IN ('draft', 'proposed', 'accepted', 'in-progress',
                   'completed', 'cancelled')
    ),
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.ltpac_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    operating_model text NOT NULL CHECK (
        operating_model IN ('ltpac-mds', 'home-health-oasis',
                            'hospice', 'inpatient-rehab', 'pacio-transition')
    ),
    instrument_code text NOT NULL,
    instrument_version text NOT NULL,
    effective_from timestamptz,
    effective_to timestamptz,
    assessment_payload jsonb NOT NULL DEFAULT '{}',
    submission_format text,
    submission_status text,
    regulatory_due_at timestamptz,
    submitted_at timestamptz,
    signed_by uuid,
    signed_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'final', 'amended', 'submitted',
                   'rejected', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, signed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.telehealth_visit (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    appointment_id uuid,
    encounter_id uuid,
    modality text NOT NULL CHECK (
        modality IN ('video', 'audio-only', 'chat', 'remote-monitoring')
    ),
    provider_id uuid,
    visit_status text NOT NULL CHECK (
        visit_status IN ('scheduled', 'waiting', 'connected', 'completed',
                         'cancelled', 'failed')
    ),
    consent_document_id uuid,
    identity_verified_at timestamptz,
    identity_verification_method text,
    location_of_patient text,
    location_of_provider text,
    platform text,
    session_id_hash bytea,
    started_at timestamptz,
    ended_at timestamptz,
    recording_document_id uuid,
    billing_context jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, appointment_id)
        REFERENCES ehr.appointment(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, consent_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, recording_document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (ended_at IS NULL OR started_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.secure_message (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    sender_principal_id uuid,
    recipient_principal_id uuid,
    thread_id uuid,
    subject text,
    body_ciphertext bytea,
    body_object_uri text,
    body_sha256 bytea,
    sensitivity_category text,
    status text NOT NULL CHECK (
        status IN ('draft', 'sent', 'delivered', 'read', 'failed',
                   'revoked', 'entered-in-error')
    ),
    sent_at timestamptz,
    read_at timestamptz,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, sender_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, recipient_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.inventory_item (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid,
    item_code text NOT NULL,
    item_name text NOT NULL,
    item_category text NOT NULL,
    udi_device_identifier text,
    lot_number text,
    serial_number text,
    expiration_date date,
    quantity numeric NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    reorder_point numeric CHECK (reorder_point >= 0),
    status text NOT NULL CHECK (
        status IN ('active', 'low-stock', 'expired', 'quarantined',
                   'recalled', 'retired')
    ),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, facility_id, item_code, lot_number),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id)
);

CREATE INDEX ed_tracking_encounter_time_idx
    ON ehr.ed_tracking_event(tenant_id, encounter_id, occurred_at);
CREATE INDEX perioperative_case_patient_status_idx
    ON ehr.perioperative_case(tenant_id, patient_id, case_status);
CREATE INDEX pregnancy_patient_status_idx
    ON ehr.pregnancy_episode(tenant_id, patient_id, status);
CREATE INDEX behavioral_episode_patient_status_idx
    ON ehr.behavioral_health_episode(tenant_id, patient_id, status);
CREATE INDEX dental_finding_patient_idx
    ON ehr.dental_anatomy_finding(tenant_id, patient_id, tooth_number);
CREATE INDEX ltpac_patient_due_idx
    ON ehr.ltpac_assessment(tenant_id, patient_id, regulatory_due_at);
CREATE INDEX telehealth_patient_status_idx
    ON ehr.telehealth_visit(tenant_id, patient_id, visit_status);
CREATE INDEX secure_message_thread_idx
    ON ehr.secure_message(tenant_id, thread_id, created_at);
CREATE INDEX inventory_facility_status_idx
    ON ehr.inventory_item(tenant_id, facility_id, status);

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'specialty_episode',
        'ed_tracking_event',
        'perioperative_case',
        'pregnancy_episode',
        'pediatric_profile',
        'behavioral_health_episode',
        'dental_anatomy_finding',
        'dental_treatment_plan',
        'ltpac_assessment',
        'telehealth_visit',
        'secure_message',
        'inventory_item'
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
