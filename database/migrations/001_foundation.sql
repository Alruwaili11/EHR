BEGIN;

CREATE SCHEMA IF NOT EXISTS ehr;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE ehr.tenant (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    slug text NOT NULL UNIQUE,
    legal_name text NOT NULL,
    residency_region text NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'suspended', 'closed')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ehr.facility (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL REFERENCES ehr.tenant(id),
    code text NOT NULL,
    name text NOT NULL,
    timezone text NOT NULL,
    country_code char(2) NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'inactive')),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, code)
);

CREATE TABLE ehr.principal (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL REFERENCES ehr.tenant(id),
    issuer text NOT NULL,
    subject text NOT NULL,
    display_name text NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'disabled', 'locked')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, issuer, subject)
);

CREATE TABLE ehr.patient (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL REFERENCES ehr.tenant(id),
    administrative_gender_code text,
    birth_date date,
    deceased_at timestamptz,
    preferred_language_code text,
    record_status text NOT NULL CHECK (
        record_status IN ('active', 'inactive', 'entered-in-error', 'merged')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id)
);

CREATE TABLE ehr.patient_name (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    use_code text NOT NULL,
    family text NOT NULL,
    given_names text[] NOT NULL DEFAULT '{}',
    prefix text[] NOT NULL DEFAULT '{}',
    suffix text[] NOT NULL DEFAULT '{}',
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    source text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE TABLE ehr.patient_identifier (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    assigning_authority text NOT NULL,
    identifier_type_code text NOT NULL,
    value_ciphertext bytea NOT NULL,
    value_lookup_hmac bytea NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'superseded', 'revoked')),
    valid_from timestamptz,
    valid_to timestamptz,
    source text NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to > valid_from)
);

CREATE UNIQUE INDEX patient_identifier_active_lookup
    ON ehr.patient_identifier (
        tenant_id,
        assigning_authority,
        identifier_type_code,
        value_lookup_hmac
    )
    WHERE status = 'active';

CREATE TABLE ehr.patient_match_review (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    candidate_patient_a uuid NOT NULL,
    candidate_patient_b uuid NOT NULL,
    algorithm_version text NOT NULL,
    confidence numeric(5,4) NOT NULL CHECK (confidence BETWEEN 0 AND 1),
    rationale_codes text[] NOT NULL,
    disposition text NOT NULL CHECK (
        disposition IN ('pending', 'same-person', 'different-person', 'deferred')
    ),
    reviewed_by uuid,
    reviewed_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, candidate_patient_a)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, candidate_patient_b)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (candidate_patient_a <> candidate_patient_b),
    CHECK (
        (disposition = 'pending' AND reviewed_at IS NULL)
        OR (disposition <> 'pending' AND reviewed_at IS NOT NULL)
    )
);

CREATE TABLE ehr.patient_merge_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    surviving_patient_id uuid NOT NULL,
    merged_patient_id uuid NOT NULL,
    merge_status text NOT NULL CHECK (
        merge_status IN ('proposed', 'approved', 'completed', 'reversed')
    ),
    reason_code text NOT NULL,
    proposed_by uuid NOT NULL,
    proposed_at timestamptz NOT NULL,
    approved_by uuid,
    approved_at timestamptz,
    first_approved_by uuid,
    second_approved_by uuid,
    reversed_by uuid,
    reversed_at timestamptz,
    reversal_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, surviving_patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, merged_patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, proposed_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, first_approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, second_approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reversed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (surviving_patient_id <> merged_patient_id),
    CHECK (
        merge_status IN ('proposed', 'approved')
        OR (
            merge_status IN ('completed', 'reversed')
            AND approved_at IS NOT NULL
            AND first_approved_by IS NOT NULL
            AND second_approved_by IS NOT NULL
            AND first_approved_by <> second_approved_by
            AND proposed_by <> first_approved_by
            AND proposed_by <> second_approved_by
        )
    ),
    CHECK (
        merge_status = 'reversed'
        AND reversed_at IS NOT NULL
        AND reversed_by IS NOT NULL
        OR merge_status <> 'reversed'
    )
);

CREATE TABLE ehr.audit_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL REFERENCES ehr.tenant(id),
    facility_id uuid,
    actor_principal_id uuid,
    patient_id uuid,
    action text NOT NULL,
    resource_type text NOT NULL,
    resource_id uuid,
    outcome text NOT NULL CHECK (outcome IN ('success', 'denied', 'error')),
    reason_code text,
    purpose text,
    policy_version text,
    correlation_id uuid NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    source_service text NOT NULL,
    prior_event_hash bytea,
    event_hash bytea NOT NULL,
    metadata_minimal jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id)
        REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, actor_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id)
);

CREATE INDEX audit_event_patient_time
    ON ehr.audit_event(tenant_id, patient_id, occurred_at DESC);
CREATE INDEX audit_event_tenant_time
    ON ehr.audit_event(tenant_id, occurred_at DESC);

-- A dedicated application role owns no tables and cannot bypass RLS. Table
-- ownership and migration execution stay with a separate migration role.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ehr_app') THEN
        CREATE ROLE ehr_app NOLOGIN;
    END IF;
END
$$;

GRANT USAGE ON SCHEMA ehr TO ehr_app;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA ehr TO ehr_app;
REVOKE UPDATE, DELETE ON ehr.audit_event FROM ehr_app;
REVOKE ALL ON ALL TABLES IN SCHEMA ehr FROM PUBLIC;

-- Every tenant-owned table must set this transaction-local value through the
-- application database role after validated JWT/SSO identity resolution.
ALTER TABLE ehr.tenant ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.tenant FORCE ROW LEVEL SECURITY;
CREATE POLICY tenant_self_isolation ON ehr.tenant
    USING (id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.facility ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.facility FORCE ROW LEVEL SECURITY;
CREATE POLICY facility_tenant_isolation ON ehr.facility
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.principal ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.principal FORCE ROW LEVEL SECURITY;
CREATE POLICY principal_tenant_isolation ON ehr.principal
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.patient ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.patient FORCE ROW LEVEL SECURITY;
CREATE POLICY patient_tenant_isolation ON ehr.patient
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.patient_name ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.patient_name FORCE ROW LEVEL SECURITY;
CREATE POLICY patient_name_tenant_isolation ON ehr.patient_name
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.patient_identifier ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.patient_identifier FORCE ROW LEVEL SECURITY;
CREATE POLICY patient_identifier_tenant_isolation ON ehr.patient_identifier
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.patient_match_review ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.patient_match_review FORCE ROW LEVEL SECURITY;
CREATE POLICY patient_match_tenant_isolation ON ehr.patient_match_review
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.patient_merge_event ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.patient_merge_event FORCE ROW LEVEL SECURITY;
CREATE POLICY patient_merge_tenant_isolation ON ehr.patient_merge_event
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

ALTER TABLE ehr.audit_event ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.audit_event FORCE ROW LEVEL SECURITY;
CREATE POLICY audit_tenant_isolation ON ehr.audit_event
    USING (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid);

-- Audit rows are append-only for application roles. Migrations use a separate
-- locked-down role, and the immutable sink is outside this database.
REVOKE UPDATE, DELETE ON ehr.audit_event FROM PUBLIC;

COMMIT;
