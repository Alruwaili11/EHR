BEGIN;

CREATE TABLE ehr.location (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    location_type text,
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'suspended')),
    parent_location_id uuid,
    metadata jsonb NOT NULL DEFAULT '{}',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, facility_id, code),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, parent_location_id)
        REFERENCES ehr.location(tenant_id, id)
);

CREATE TABLE ehr.provider (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid,
    npi text,
    display_name text NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'suspended')),
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    UNIQUE (tenant_id, npi)
);

CREATE TABLE ehr.patient_contact (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    contact_type text NOT NULL,
    use_code text,
    value text NOT NULL,
    encrypted boolean NOT NULL DEFAULT false,
    valid_from timestamptz,
    valid_to timestamptz,
    source text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to > valid_from)
);

CREATE TABLE ehr.patient_relationship (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    related_principal_id uuid,
    related_patient_id uuid,
    relationship_code text NOT NULL,
    authority_scope jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'revoked', 'expired')),
    valid_from timestamptz,
    valid_to timestamptz,
    consent_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, related_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, related_patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    CHECK (related_principal_id IS NOT NULL OR related_patient_id IS NOT NULL),
    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to > valid_from)
);

CREATE TABLE ehr.appointment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    location_id uuid,
    patient_id uuid NOT NULL,
    provider_id uuid,
    status text NOT NULL,
    appointment_type text,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL,
    timezone text NOT NULL,
    source_timezone text,
    reason text,
    version integer NOT NULL DEFAULT 1,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    CHECK (ends_at > starts_at)
);

CREATE TABLE ehr.encounter (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    location_id uuid,
    patient_id uuid NOT NULL,
    appointment_id uuid,
    encounter_class text NOT NULL,
    encounter_type text,
    status text NOT NULL CHECK (
        status IN ('planned', 'in-progress', 'on-hold', 'finished', 'cancelled',
                   'entered-in-error')
    ),
    started_at timestamptz,
    ended_at timestamptz,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, appointment_id) REFERENCES ehr.appointment(tenant_id, id),
    CHECK (ended_at IS NULL OR started_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.terminology_system (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_uri text NOT NULL UNIQUE,
    name text NOT NULL,
    proprietary boolean NOT NULL DEFAULT false,
    license_terms text,
    status text NOT NULL CHECK (status IN ('active', 'retired'))
);

CREATE TABLE ehr.terminology_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    system_id uuid NOT NULL REFERENCES ehr.terminology_system(id),
    release_name text NOT NULL,
    effective_date date,
    imported_at timestamptz NOT NULL DEFAULT now(),
    source_hash bytea,
    status text NOT NULL CHECK (status IN ('draft', 'active', 'superseded', 'retired')),
    UNIQUE (system_id, release_name)
);

CREATE TABLE ehr.terminology_concept (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    system_id uuid NOT NULL REFERENCES ehr.terminology_system(id),
    release_id uuid NOT NULL REFERENCES ehr.terminology_release(id),
    code text NOT NULL,
    display text,
    inactive boolean NOT NULL DEFAULT false,
    properties jsonb NOT NULL DEFAULT '{}',
    UNIQUE (release_id, code)
);

CREATE TABLE ehr.terminology_mapping (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    source_concept_id uuid NOT NULL REFERENCES ehr.terminology_concept(id),
    target_concept_id uuid NOT NULL REFERENCES ehr.terminology_concept(id),
    equivalence text NOT NULL CHECK (
        equivalence IN ('equivalent', 'equal', 'wider', 'narrower',
                        'inexact', 'unmatched', 'disjoint')
    ),
    valid_from date,
    valid_to date,
    provenance jsonb NOT NULL DEFAULT '{}',
    UNIQUE (source_concept_id, target_concept_id, valid_from)
);

CREATE TABLE ehr.value_set (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    canonical_uri text NOT NULL,
    name text NOT NULL,
    status text NOT NULL CHECK (status IN ('draft', 'active', 'retired')),
    effective_from timestamptz,
    effective_to timestamptz,
    approval jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, canonical_uri)
);

CREATE TABLE ehr.value_set_member (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    value_set_id uuid NOT NULL,
    concept_id uuid NOT NULL REFERENCES ehr.terminology_concept(id),
    include_mode text NOT NULL CHECK (include_mode IN ('include', 'exclude')),
    valid_from timestamptz,
    valid_to timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (value_set_id, concept_id, include_mode),
    FOREIGN KEY (tenant_id, value_set_id)
        REFERENCES ehr.value_set(tenant_id, id)
);

CREATE TABLE ehr.coverage (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    payer_code text,
    plan_code text,
    member_identifier_ciphertext bytea,
    member_identifier_hmac bytea,
    subscriber_relationship text,
    status text NOT NULL CHECK (status IN ('active', 'cancelled', 'draft', 'entered-in-error')),
    effective_from date,
    effective_to date,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.problem (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    code_system text NOT NULL,
    code text NOT NULL,
    display text,
    clinical_status text NOT NULL,
    verification_status text NOT NULL,
    severity text,
    onset_at timestamptz,
    resolved_at timestamptz,
    recorded_by uuid,
    version integer NOT NULL DEFAULT 1,
    status text NOT NULL CHECK (status IN ('active', 'amended', 'entered-in-error')),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (resolved_at IS NULL OR onset_at IS NULL OR resolved_at >= onset_at)
);

CREATE TABLE ehr.allergy_intolerance (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    substance_code_system text NOT NULL,
    substance_code text NOT NULL,
    substance_display text,
    allergy_type text NOT NULL CHECK (allergy_type IN ('allergy', 'intolerance')),
    category text,
    criticality text,
    clinical_status text NOT NULL,
    verification_status text NOT NULL,
    reactions jsonb NOT NULL DEFAULT '[]',
    onset_at timestamptz,
    recorded_by uuid,
    status text NOT NULL CHECK (status IN ('active', 'amended', 'entered-in-error')),
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.medication_statement (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    medication_code_system text NOT NULL,
    medication_code text NOT NULL,
    medication_display text,
    status text NOT NULL,
    source text NOT NULL,
    effective_from timestamptz,
    effective_to timestamptz,
    sig jsonb NOT NULL DEFAULT '{}',
    source_document_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id)
);

CREATE TABLE ehr.medication_order (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    prescriber_id uuid,
    medication_code_system text NOT NULL,
    medication_code text NOT NULL,
    medication_display text,
    dose_quantity numeric,
    dose_unit_ucum text,
    route_code text,
    timing jsonb NOT NULL DEFAULT '{}',
    indication text,
    priority text NOT NULL DEFAULT 'routine',
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'on-hold', 'cancelled', 'completed',
                   'entered-in-error', 'stopped')
    ),
    dispensed_code_system text,
    dispensed_code text,
    dispense_quantity numeric,
    dispense_unit_ucum text,
    refills integer,
    authored_at timestamptz NOT NULL DEFAULT now(),
    idempotency_key uuid,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, prescriber_id) REFERENCES ehr.provider(tenant_id, id)
);

CREATE TABLE ehr.medication_reconciliation (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    reconciliation_type text NOT NULL CHECK (
        reconciliation_type IN ('admission', 'transfer', 'discharge', 'clinic',
                                'other')
    ),
    status text NOT NULL CHECK (
        status IN ('pending', 'in-progress', 'completed', 'cancelled')
    ),
    reconciled_by uuid,
    reconciled_at timestamptz,
    findings jsonb NOT NULL DEFAULT '[]',
    source_document_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.service_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    requester_id uuid,
    code_system text NOT NULL,
    code text NOT NULL,
    display text,
    category text,
    intent text NOT NULL,
    priority text NOT NULL DEFAULT 'routine',
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'on-hold', 'completed', 'revoked',
                   'cancelled', 'entered-in-error')
    ),
    authored_at timestamptz NOT NULL DEFAULT now(),
    idempotency_key uuid,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, requester_id) REFERENCES ehr.provider(tenant_id, id)
);

CREATE TABLE ehr.observation (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    code_system text NOT NULL,
    code text NOT NULL,
    display text,
    status text NOT NULL CHECK (
        status IN ('registered', 'preliminary', 'final', 'amended', 'corrected',
                   'cancelled', 'entered-in-error', 'unknown')
    ),
    category text,
    effective_at timestamptz,
    issued_at timestamptz,
    value_kind text,
    value_text text,
    value_quantity numeric,
    value_unit_ucum text,
    reference_range jsonb,
    interpretation text,
    specimen_id uuid,
    source_document_id uuid,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id)
);

CREATE TABLE ehr.document (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    author_principal_id uuid,
    document_type text,
    mime_type text NOT NULL,
    title text,
    object_storage_uri text,
    object_sha256 bytea,
    object_size_bytes bigint,
    malware_status text NOT NULL DEFAULT 'pending' CHECK (
        malware_status IN ('pending', 'clean', 'infected', 'scan-error')
    ),
    provenance jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'preliminary', 'final', 'amended', 'entered-in-error')
    ),
    signed_at timestamptz,
    signed_by uuid,
    version integer NOT NULL DEFAULT 1,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, author_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, signed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (signed_at IS NULL OR signed_by IS NOT NULL)
);

CREATE TABLE ehr.consent (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    consent_category text NOT NULL,
    sensitive_category text,
    status text NOT NULL CHECK (
        status IN ('draft', 'proposed', 'active', 'inactive', 'rejected',
                   'entered-in-error', 'revoked')
    ),
    scope text,
    granted_to jsonb NOT NULL DEFAULT '[]',
    legal_basis text,
    effective_from timestamptz,
    effective_to timestamptz,
    source_document_id uuid,
    witnessed_by uuid,
    revoked_at timestamptz,
    revoked_by uuid,
    revocation_reason text,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, source_document_id) REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, witnessed_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, revoked_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from),
    CHECK (status <> 'revoked' OR (revoked_at IS NOT NULL AND revoked_by IS NOT NULL))
);

ALTER TABLE ehr.patient_relationship
    ADD CONSTRAINT patient_relationship_consent_fk
    FOREIGN KEY (tenant_id, consent_id) REFERENCES ehr.consent(tenant_id, id);

ALTER TABLE ehr.medication_statement
    ADD CONSTRAINT medication_statement_source_document_fk
    FOREIGN KEY (tenant_id, source_document_id)
    REFERENCES ehr.document(tenant_id, id);

ALTER TABLE ehr.medication_reconciliation
    ADD CONSTRAINT medication_reconciliation_source_document_fk
    FOREIGN KEY (tenant_id, source_document_id)
    REFERENCES ehr.document(tenant_id, id);

CREATE INDEX location_facility_status_idx
    ON ehr.location(tenant_id, facility_id, status);
CREATE INDEX appointment_patient_time_idx
    ON ehr.appointment(tenant_id, patient_id, starts_at);
CREATE INDEX appointment_facility_status_time_idx
    ON ehr.appointment(tenant_id, facility_id, status, starts_at);
CREATE INDEX encounter_patient_status_time_idx
    ON ehr.encounter(tenant_id, patient_id, status, started_at);
CREATE INDEX coverage_patient_status_idx
    ON ehr.coverage(tenant_id, patient_id, status);
CREATE INDEX problem_patient_status_idx
    ON ehr.problem(tenant_id, patient_id, status);
CREATE INDEX allergy_patient_status_idx
    ON ehr.allergy_intolerance(tenant_id, patient_id, status);
CREATE INDEX medication_order_patient_status_idx
    ON ehr.medication_order(tenant_id, patient_id, status);
CREATE INDEX medication_reconciliation_patient_idx
    ON ehr.medication_reconciliation(tenant_id, patient_id, created_at);
CREATE INDEX service_request_patient_status_idx
    ON ehr.service_request(tenant_id, patient_id, status);
CREATE INDEX observation_patient_code_time_idx
    ON ehr.observation(tenant_id, patient_id, code, effective_at DESC);
CREATE INDEX document_patient_status_idx
    ON ehr.document(tenant_id, patient_id, status);
CREATE INDEX consent_patient_category_status_idx
    ON ehr.consent(tenant_id, patient_id, consent_category, status);
CREATE INDEX terminology_concept_lookup_idx
    ON ehr.terminology_concept(release_id, code);

DO $$
DECLARE
    tenant_table text;
    policy_name text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'location',
        'provider',
        'patient_contact',
        'patient_relationship',
        'appointment',
        'encounter',
        'value_set',
        'value_set_member',
        'coverage',
        'problem',
        'allergy_intolerance',
        'medication_statement',
        'medication_order',
        'medication_reconciliation',
        'service_request',
        'observation',
        'document',
        'consent'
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
        policy_name := tenant_table || '_tenant_isolation';
        EXECUTE format(
            'CREATE POLICY %I ON ehr.%I
             USING (tenant_id = NULLIF(
                 current_setting(''ehr.tenant_id'', true), ''''
             )::uuid)
             WITH CHECK (tenant_id = NULLIF(
                 current_setting(''ehr.tenant_id'', true), ''''
             )::uuid)',
            policy_name,
            tenant_table
        );
        EXECUTE format(
            'GRANT SELECT, INSERT, UPDATE ON ehr.%I TO ehr_app',
            tenant_table
        );
    END LOOP;
END
$$;

GRANT SELECT ON
    ehr.terminology_system,
    ehr.terminology_release,
    ehr.terminology_concept,
    ehr.terminology_mapping
TO ehr_app;

COMMIT;
