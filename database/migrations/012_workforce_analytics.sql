BEGIN;

CREATE TABLE ehr.provider_credential (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    credential_type text NOT NULL,
    credential_name text,
    issuer text,
    identifier_ciphertext bytea,
    identifier_lookup_hmac bytea,
    status text NOT NULL CHECK (
        status IN ('draft', 'verified', 'expired', 'suspended',
                   'revoked', 'entered-in-error')
    ),
    issued_at date,
    expires_at date,
    verified_at timestamptz,
    verified_by uuid,
    document_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, verified_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, document_id) REFERENCES ehr.document(tenant_id, id),
    CHECK (expires_at IS NULL OR issued_at IS NULL OR expires_at >= issued_at)
);

CREATE TABLE ehr.provider_privilege (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    privilege_code text NOT NULL,
    scope jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('requested', 'approved', 'suspended',
                   'expired', 'revoked', 'denied')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    approved_by uuid,
    approved_at timestamptz,
    supervision_rule jsonb,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.staff_competency (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    competency_code text NOT NULL,
    training_status text NOT NULL CHECK (
        training_status IN ('not-started', 'in-progress', 'completed',
                            'expired', 'waived', 'failed')
    ),
    completed_at timestamptz,
    expires_at timestamptz,
    assessor_id uuid,
    evidence_document_id uuid,
    version text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, assessor_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id)
);

CREATE TABLE ehr.staff_shift_assignment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    location_id uuid,
    shift_start timestamptz NOT NULL,
    shift_end timestamptz NOT NULL,
    role_at_shift text,
    fatigue_score numeric,
    fatigue_policy_version text,
    status text NOT NULL CHECK (
        status IN ('scheduled', 'confirmed', 'in-progress',
                   'completed', 'cancelled')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    CHECK (shift_end > shift_start)
);

CREATE TABLE ehr.on_call_roster (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    specialty text NOT NULL,
    provider_id uuid NOT NULL,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL,
    status text NOT NULL CHECK (
        status IN ('scheduled', 'active', 'completed', 'cancelled')
    ),
    contact_method text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    CHECK (ends_at > starts_at)
);

CREATE TABLE ehr.item_master (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    item_code text NOT NULL,
    item_name text NOT NULL,
    category text NOT NULL,
    udi_device_identifier text,
    unit_of_measure text,
    controlled boolean NOT NULL DEFAULT false,
    substitute_codes text[] NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('active', 'inactive', 'retired')
    ),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, item_code)
);

CREATE TABLE ehr.inventory_lot (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    item_id uuid NOT NULL,
    lot_number text,
    serial_number text,
    expiration_date date,
    quantity numeric NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    reorder_point numeric CHECK (reorder_point >= 0),
    status text NOT NULL CHECK (
        status IN ('available', 'reserved', 'quarantined',
                   'expired', 'recalled', 'depleted')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, item_id) REFERENCES ehr.item_master(tenant_id, id)
);

CREATE TABLE ehr.recall_record (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    recall_source text NOT NULL,
    recall_number text NOT NULL,
    item_id uuid,
    lot_number text,
    udi_device_identifier text,
    severity text,
    status text NOT NULL CHECK (
        status IN ('issued', 'assessing', 'quarantine',
                   'resolved', 'closed')
    ),
    issued_at timestamptz,
    resolved_at timestamptz,
    affected_quantity numeric,
    disposition jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, item_id)
        REFERENCES ehr.item_master(tenant_id, id)
);

CREATE TABLE ehr.preference_card (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    procedure_code text NOT NULL,
    provider_id uuid,
    instruments jsonb NOT NULL DEFAULT '[]',
    implants jsonb NOT NULL DEFAULT '[]',
    medications jsonb NOT NULL DEFAULT '[]',
    supplies jsonb NOT NULL DEFAULT '[]',
    version text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'active', 'retired')
    ),
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, facility_id, procedure_code, provider_id, version),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.equipment_asset (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid,
    location_id uuid,
    asset_tag text NOT NULL,
    asset_name text NOT NULL,
    equipment_type text,
    manufacturer text,
    model text,
    serial_number text,
    udi_device_identifier text,
    maintenance_status text NOT NULL CHECK (
        maintenance_status IN ('operational', 'maintenance',
                               'failed', 'retired', 'quarantined')
    ),
    last_maintenance_at timestamptz,
    next_maintenance_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, facility_id, asset_tag),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id)
);

CREATE TABLE ehr.bed_assignment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    location_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    bed_status text NOT NULL CHECK (
        bed_status IN ('available', 'occupied', 'cleaning',
                       'blocked', 'maintenance', 'isolation')
    ),
    assigned_at timestamptz,
    released_at timestamptz,
    acuity integer CHECK (acuity BETWEEN 1 AND 5),
    surge_capacity boolean NOT NULL DEFAULT false,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    CHECK (released_at IS NULL OR assigned_at IS NULL OR released_at >= assigned_at)
);

CREATE TABLE ehr.emergency_registration (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    provisional_patient_id uuid,
    encounter_id uuid,
    emergency_identifier text NOT NULL,
    identity_status text NOT NULL CHECK (
        identity_status IN ('provisional', 'identity-verification',
                            'reconciled', 'confirmed', 'cancelled')
    ),
    reconciliation_due_at timestamptz,
    reconciled_patient_id uuid,
    reconciled_at timestamptz,
    reconciled_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, emergency_identifier),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provisional_patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.quality_measure_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    measure_id text NOT NULL,
    measure_version text NOT NULL,
    measure_family text NOT NULL,
    specification jsonb NOT NULL DEFAULT '{}',
    value_set_release_ids jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('draft', 'validated', 'approved',
                   'active', 'suspended', 'retired')
    ),
    effective_from date,
    effective_to date,
    owner_id uuid,
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, measure_id, measure_version),
    FOREIGN KEY (tenant_id, owner_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.quality_measure_result (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    measure_release_id uuid NOT NULL,
    reporting_period_start date NOT NULL,
    reporting_period_end date NOT NULL,
    numerator boolean,
    denominator boolean,
    exclusion boolean,
    exception_status text,
    gap_status text,
    calculated_value numeric,
    calculation_metadata jsonb NOT NULL DEFAULT '{}',
    calculated_at timestamptz NOT NULL DEFAULT now(),
    calculated_by text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, measure_release_id)
        REFERENCES ehr.quality_measure_release(tenant_id, id),
    CHECK (reporting_period_end >= reporting_period_start)
);

CREATE TABLE ehr.patient_attribution (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    payer_code text,
    provider_id uuid,
    facility_id uuid,
    risk_score numeric,
    risk_model text,
    risk_model_version text,
    effective_from date NOT NULL,
    effective_to date,
    status text NOT NULL CHECK (
        status IN ('active', 'inactive', 'disputed',
                   'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.gap_in_care (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    measure_release_id uuid,
    gap_type text NOT NULL,
    gap_status text NOT NULL CHECK (
        gap_status IN ('open', 'scheduled', 'closed',
                       'deferred', 'entered-in-error')
    ),
    detected_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz,
    outreach_status text,
    assigned_to uuid,
    closed_at timestamptz,
    closure_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, measure_release_id)
        REFERENCES ehr.quality_measure_release(tenant_id, id),
    FOREIGN KEY (tenant_id, assigned_to)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.deidentified_dataset (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    dataset_name text NOT NULL,
    purpose text NOT NULL,
    deidentification_method text NOT NULL,
    deidentification_version text NOT NULL,
    small_cell_threshold integer,
    reidentification_risk_assessment jsonb NOT NULL DEFAULT '{}',
    approved_by uuid,
    approved_at timestamptz,
    object_storage_uri text,
    object_sha256 bytea,
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'active',
                   'expired', 'destroyed')
    ),
    expires_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.report_job (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    report_name text NOT NULL,
    report_version text NOT NULL,
    report_parameters jsonb NOT NULL DEFAULT '{}',
    requester_id uuid,
    dataset_id uuid,
    output_format text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('queued', 'running', 'completed',
                   'failed', 'cancelled', 'expired')
    ),
    object_storage_uri text,
    object_sha256 bytea,
    scheduled_at timestamptz,
    completed_at timestamptz,
    expires_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, requester_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, dataset_id)
        REFERENCES ehr.deidentified_dataset(tenant_id, id)
);

CREATE TABLE ehr.report_access_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    report_job_id uuid NOT NULL,
    actor_principal_id uuid,
    action text NOT NULL CHECK (
        action IN ('view', 'download', 'export', 'print', 'delete')
    ),
    outcome text NOT NULL CHECK (
        outcome IN ('success', 'denied', 'failed')
    ),
    purpose text,
    correlation_id uuid NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, report_job_id)
        REFERENCES ehr.report_job(tenant_id, id),
    FOREIGN KEY (tenant_id, actor_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE INDEX provider_credential_expiry_idx
    ON ehr.provider_credential(tenant_id, status, expires_at);
CREATE INDEX provider_privilege_status_idx
    ON ehr.provider_privilege(tenant_id, facility_id, status);
CREATE INDEX staff_shift_principal_idx
    ON ehr.staff_shift_assignment(tenant_id, principal_id, shift_start);
CREATE INDEX inventory_lot_status_idx
    ON ehr.inventory_lot(tenant_id, facility_id, status);
CREATE INDEX recall_status_idx
    ON ehr.recall_record(tenant_id, status, issued_at);
CREATE INDEX equipment_next_maintenance_idx
    ON ehr.equipment_asset(tenant_id, next_maintenance_at);
CREATE INDEX bed_status_idx
    ON ehr.bed_assignment(tenant_id, facility_id, bed_status);
CREATE INDEX emergency_reconciliation_idx
    ON ehr.emergency_registration(
        tenant_id, identity_status, reconciliation_due_at
    );
CREATE INDEX quality_result_period_idx
    ON ehr.quality_measure_result(
        tenant_id, reporting_period_start, reporting_period_end
    );
CREATE INDEX patient_attribution_status_idx
    ON ehr.patient_attribution(tenant_id, patient_id, status);
CREATE INDEX gap_in_care_status_idx
    ON ehr.gap_in_care(tenant_id, gap_status, due_at);
CREATE INDEX report_job_status_idx
    ON ehr.report_job(tenant_id, status, scheduled_at);

CREATE OR REPLACE FUNCTION ehr.prevent_operations_analytics_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'closed credential, result or report history is immutable';
END
$$;

CREATE TRIGGER quality_result_append_only
BEFORE UPDATE OR DELETE ON ehr.quality_measure_result
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_operations_analytics_mutation();

CREATE TRIGGER report_access_append_only
BEFORE UPDATE OR DELETE ON ehr.report_access_event
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_operations_analytics_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'provider_credential',
        'provider_privilege',
        'staff_competency',
        'staff_shift_assignment',
        'on_call_roster',
        'item_master',
        'inventory_lot',
        'recall_record',
        'preference_card',
        'equipment_asset',
        'bed_assignment',
        'emergency_registration',
        'quality_measure_release',
        'quality_measure_result',
        'patient_attribution',
        'gap_in_care',
        'deidentified_dataset',
        'report_job',
        'report_access_event'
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
