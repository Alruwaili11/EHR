BEGIN;

CREATE TABLE ehr.role (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    code text NOT NULL,
    name text NOT NULL,
    role_type text NOT NULL CHECK (role_type IN ('system', 'tenant')),
    status text NOT NULL CHECK (status IN ('active', 'inactive')),
    UNIQUE (tenant_id, code),
    UNIQUE (tenant_id, id)
);

CREATE TABLE ehr.permission (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code text NOT NULL,
    description text NOT NULL,
    risk_level text NOT NULL CHECK (risk_level IN ('normal', 'high', 'critical')),
    UNIQUE (code)
);

CREATE TABLE ehr.role_permission (
    tenant_id uuid NOT NULL,
    role_id uuid NOT NULL,
    permission_code text NOT NULL REFERENCES ehr.permission(code),
    approved_by uuid,
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    status text NOT NULL CHECK (status IN ('active', 'revoked')),
    PRIMARY KEY (tenant_id, role_id, permission_code, valid_from),
    FOREIGN KEY (role_id) REFERENCES ehr.role(id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE TABLE ehr.principal_role (
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    role_id uuid NOT NULL,
    assigned_by uuid NOT NULL,
    assigned_at timestamptz NOT NULL DEFAULT now(),
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    status text NOT NULL CHECK (status IN ('active', 'revoked', 'expired')),
    revocation_reason text,
    PRIMARY KEY (tenant_id, principal_id, role_id, assigned_at),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, role_id) REFERENCES ehr.role(tenant_id, id),
    FOREIGN KEY (tenant_id, assigned_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

CREATE TABLE ehr.principal_facility_assignment (
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    assignment_type text NOT NULL CHECK (
        assignment_type IN ('employee', 'credentialed', 'contractor', 'patient',
                            'proxy', 'coverage-only')
    ),
    valid_from timestamptz NOT NULL DEFAULT now(),
    valid_to timestamptz,
    status text NOT NULL CHECK (status IN ('active', 'revoked', 'expired')),
    PRIMARY KEY (tenant_id, principal_id, facility_id, valid_from),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

CREATE TABLE ehr.abac_policy (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    policy_name text NOT NULL,
    policy_version text NOT NULL,
    status text NOT NULL CHECK (status IN ('draft', 'approved', 'active', 'retired')),
    applicable_scope jsonb NOT NULL DEFAULT '{}',
    expression jsonb NOT NULL,
    approved_by uuid,
    approved_at timestamptz,
    effective_from timestamptz,
    effective_to timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, policy_name, policy_version),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE TABLE ehr.session (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    issuer text NOT NULL,
    subject_hash bytea NOT NULL,
    assurance_level text NOT NULL,
    mfa_verified boolean NOT NULL DEFAULT false,
    device_fingerprint_hash bytea,
    ip_risk text,
    status text NOT NULL CHECK (
        status IN ('active', 'expired', 'revoked', 'locked', 'terminated')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    revoked_by uuid,
    revoked_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, revoked_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (expires_at > created_at),
    CHECK (status <> 'revoked' OR revoked_at IS NOT NULL)
);

CREATE TABLE ehr.break_glass_grant (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    facility_id uuid,
    reason text NOT NULL,
    purpose text NOT NULL,
    approved_by uuid,
    status text NOT NULL CHECK (
        status IN ('active', 'expired', 'revoked', 'reviewed')
    ),
    granted_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    revoked_by uuid,
    reviewed_at timestamptz,
    reviewed_by uuid,
    review_disposition text,
    review_notes text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, revoked_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (expires_at > granted_at),
    CHECK (
        status <> 'reviewed'
        OR (reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL
            AND review_disposition IS NOT NULL)
    )
);

CREATE TABLE ehr.key_scope (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    environment text NOT NULL CHECK (
        environment IN ('development', 'test', 'training', 'production')
    ),
    purpose text NOT NULL,
    key_alias text NOT NULL,
    cipher_format_version integer NOT NULL,
    status text NOT NULL CHECK (
        status IN ('pending', 'active', 'rotating', 'retired', 'destroyed')
    ),
    active_from timestamptz,
    retired_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, environment, purpose, key_alias),
    UNIQUE (tenant_id, id)
);

INSERT INTO ehr.permission (code, description, risk_level) VALUES
    ('patient.search', 'Search for patients', 'normal'),
    ('patient.read', 'Read a patient chart', 'high'),
    ('patient.write', 'Create or update patient demographics', 'high'),
    ('patient.export', 'Export or bulk-download patient data', 'critical'),
    ('patient.merge', 'Propose or execute patient record merges', 'critical'),
    ('break_glass.activate', 'Activate a patient-specific emergency grant', 'critical'),
    ('break_glass.review', 'Review break-glass access', 'critical'),
    ('clinical.note.sign', 'Sign clinical documentation', 'high'),
    ('clinical.note.cosign', 'Cosign trainee or supervised documentation', 'high'),
    ('medication.order', 'Create or modify medication orders', 'critical'),
    ('medication.administer', 'Record medication administration', 'critical'),
    ('allergy.verify', 'Verify or reconcile allergy records', 'critical'),
    ('result.acknowledge', 'Acknowledge a critical result', 'critical'),
    ('consent.write', 'Create or revoke a consent record', 'critical'),
    ('proxy.write', 'Create or revoke caregiver/proxy access', 'critical'),
    ('audit.read', 'Read audit events', 'critical'),
    ('role.assign', 'Assign or revoke user roles', 'critical'),
    ('policy.approve', 'Approve security or clinical policy changes', 'critical'),
    ('key.manage', 'Manage encryption key scopes', 'critical'),
    ('export.report', 'Create or export reports', 'critical');

INSERT INTO ehr.role (tenant_id, code, name, role_type, status) VALUES
    (NULL, 'patient', 'Patient', 'system', 'active'),
    (NULL, 'caregiver', 'Caregiver or proxy', 'system', 'active'),
    (NULL, 'nurse', 'Nurse', 'system', 'active'),
    (NULL, 'charge_nurse', 'Charge nurse', 'system', 'active'),
    (NULL, 'provider', 'Provider', 'system', 'active'),
    (NULL, 'specialist', 'Specialist', 'system', 'active'),
    (NULL, 'resident', 'Resident or trainee', 'system', 'active'),
    (NULL, 'administrator', 'Administrator', 'system', 'active'),
    (NULL, 'billing', 'Billing', 'system', 'active'),
    (NULL, 'laboratory', 'Laboratory', 'system', 'active'),
    (NULL, 'pharmacy', 'Pharmacy', 'system', 'active'),
    (NULL, 'auditor', 'Auditor', 'system', 'active'),
    (NULL, 'privacy_officer', 'Privacy officer', 'system', 'active'),
    (NULL, 'security_officer', 'Security officer', 'system', 'active'),
    (NULL, 'service_account', 'Interface or service account', 'system', 'active');

CREATE OR REPLACE FUNCTION ehr.prevent_audit_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'ehr.audit_event is append-only';
END
$$;

CREATE TRIGGER audit_event_append_only
BEFORE UPDATE OR DELETE ON ehr.audit_event
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_audit_mutation();

CREATE OR REPLACE FUNCTION ehr.verify_audit_hash_chain(
    p_tenant_id uuid,
    p_from timestamptz DEFAULT NULL,
    p_to timestamptz DEFAULT NULL
)
RETURNS TABLE (
    event_id uuid,
    expected_prior_hash bytea,
    actual_prior_hash bytea,
    valid boolean
)
LANGUAGE sql
STABLE
AS $$
    WITH ordered AS (
        SELECT
            id,
            prior_event_hash,
            lag(event_hash) OVER (
                PARTITION BY tenant_id
                ORDER BY occurred_at, id
            ) AS previous_event_hash,
            occurred_at
        FROM ehr.audit_event
        WHERE tenant_id = p_tenant_id
          AND (p_from IS NULL OR occurred_at >= p_from)
          AND (p_to IS NULL OR occurred_at <= p_to)
    )
    SELECT
        id,
        previous_event_hash,
        prior_event_hash,
        previous_event_hash IS NOT DISTINCT FROM prior_event_hash
    FROM ordered
    ORDER BY occurred_at
$$;

-- RLS for authorization and session records. System roles remain readable by
-- authenticated application principals; tenant-owned policy and access records
-- are restricted to their resolved tenant.
ALTER TABLE ehr.role ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.role FORCE ROW LEVEL SECURITY;
CREATE POLICY role_tenant_or_system_isolation ON ehr.role
    USING (
        tenant_id IS NULL
        OR tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid
    )
    WITH CHECK (
        tenant_id IS NULL
        OR tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid
    );

ALTER TABLE ehr.permission ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.permission FORCE ROW LEVEL SECURITY;
CREATE POLICY permission_authenticated_read ON ehr.permission
    USING (NULLIF(current_setting('ehr.tenant_id', true), '') IS NOT NULL);

ALTER TABLE ehr.role_permission ENABLE ROW LEVEL SECURITY;
ALTER TABLE ehr.role_permission FORCE ROW LEVEL SECURITY;
CREATE POLICY role_permission_tenant_or_system_isolation ON ehr.role_permission
    USING (
        tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid
    )
    WITH CHECK (
        tenant_id = NULLIF(current_setting('ehr.tenant_id', true), '')::uuid
    );

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'principal_role',
        'principal_facility_assignment',
        'abac_policy',
        'session',
        'break_glass_grant',
        'key_scope'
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
             USING (
                 tenant_id IS NULL
                 OR tenant_id = NULLIF(
                     current_setting(''ehr.tenant_id'', true), ''''
                 )::uuid
             )
             WITH CHECK (
                 tenant_id IS NULL
                 OR tenant_id = NULLIF(
                     current_setting(''ehr.tenant_id'', true), ''''
                 )::uuid
             )',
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

GRANT SELECT ON ehr.role, ehr.permission, ehr.role_permission TO ehr_app;

COMMIT;
