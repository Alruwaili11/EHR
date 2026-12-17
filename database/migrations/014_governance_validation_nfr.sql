BEGIN;

CREATE TABLE ehr.change_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    change_number text NOT NULL,
    title text NOT NULL,
    description text NOT NULL,
    change_type text NOT NULL CHECK (
        change_type IN ('configuration', 'clinical-rule', 'interface',
                        'security', 'database', 'application',
                        'terminology', 'emergency')
    ),
    risk_level text NOT NULL CHECK (
        risk_level IN ('low', 'moderate', 'high', 'critical')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'review', 'approved', 'scheduled',
                   'implemented', 'failed', 'rolled-back', 'closed')
    ),
    requested_by uuid,
    approved_by uuid,
    approved_at timestamptz,
    scheduled_at timestamptz,
    implemented_at timestamptz,
    rollback_plan jsonb NOT NULL DEFAULT '{}',
    evidence_references jsonb NOT NULL DEFAULT '[]',
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, change_number),
    FOREIGN KEY (tenant_id, requested_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    release_version text NOT NULL,
    environment text NOT NULL CHECK (
        environment IN ('development', 'test', 'training', 'staging',
                        'production')
    ),
    status text NOT NULL CHECK (
        status IN ('planned', 'build', 'testing', 'approved',
                   'deployed', 'rollback', 'closed')
    ),
    git_commit text,
    artifact_digest bytea,
    change_request_ids jsonb NOT NULL DEFAULT '[]',
    deployment_at timestamptz,
    deployed_by uuid,
    rollback_at timestamptz,
    rollback_reason text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, release_version, environment),
    FOREIGN KEY (tenant_id, deployed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.training_record (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid NOT NULL,
    course_code text NOT NULL,
    course_version text NOT NULL,
    competency_type text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('assigned', 'in-progress', 'completed',
                   'failed', 'expired', 'waived')
    ),
    completed_at timestamptz,
    expires_at timestamptz,
    assessor_id uuid,
    evidence_document_id uuid,
    score numeric,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, assessor_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id)
);

CREATE TABLE ehr.cutover_plan (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid,
    cutover_name text NOT NULL,
    planned_at timestamptz NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'coexistence',
                   'cutover', 'hypercare', 'completed',
                   'rolled-back')
    ),
    source_systems jsonb NOT NULL DEFAULT '[]',
    target_state jsonb NOT NULL DEFAULT '{}',
    stop_criteria jsonb NOT NULL DEFAULT '[]',
    rollback_criteria jsonb NOT NULL DEFAULT '[]',
    rollback_plan jsonb NOT NULL DEFAULT '{}',
    go_no_go_owner_id uuid,
    completed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id)
        REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, go_no_go_owner_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.requirement (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    requirement_key text NOT NULL,
    module_group text NOT NULL,
    requirement_text text NOT NULL,
    requirement_type text NOT NULL CHECK (
        requirement_type IN ('functional', 'safety', 'security',
                             'privacy', 'interoperability', 'regulatory',
                             'nfr', 'accessibility', 'operational')
    ),
    priority text NOT NULL CHECK (
        priority IN ('must', 'should', 'could')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'implemented',
                   'verified', 'deferred', 'retired')
    ),
    source_reference text,
    owner_id uuid,
    version text NOT NULL,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, requirement_key, version),
    FOREIGN KEY (tenant_id, owner_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.test_evidence (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    requirement_id uuid,
    test_suite text NOT NULL,
    test_case text NOT NULL,
    test_type text NOT NULL CHECK (
        test_type IN ('unit', 'integration', 'clinical',
                      'uat', 'interface', 'load', 'security',
                      'accessibility', 'migration', 'backup',
                      'pen-test', 'negative')
    ),
    environment text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('planned', 'running', 'passed',
                   'failed', 'blocked', 'waived')
    ),
    result_summary text,
    evidence_document_id uuid,
    executed_at timestamptz,
    executed_by uuid,
    defect_reference text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, requirement_id)
        REFERENCES ehr.requirement(tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, executed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.nfr_measurement (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    category text NOT NULL,
    metric_name text NOT NULL,
    target_value text NOT NULL,
    measured_value text,
    unit text,
    environment text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('planned', 'measuring', 'passed',
                   'failed', 'accepted-risk')
    ),
    measured_at timestamptz,
    evidence_document_id uuid,
    accepted_by uuid,
    accepted_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, accepted_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.production_gate (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    gate_name text NOT NULL,
    gate_owner text NOT NULL,
    gate_status text NOT NULL CHECK (
        gate_status IN ('open', 'in-review', 'approved',
                        'denied', 'waived')
    ),
    criteria jsonb NOT NULL DEFAULT '[]',
    evidence_references jsonb NOT NULL DEFAULT '[]',
    approver_id uuid,
    approved_at timestamptz,
    waiver_reason text,
    release_id uuid,
    cutover_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, approver_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, release_id)
        REFERENCES ehr.release(tenant_id, id),
    FOREIGN KEY (tenant_id, cutover_id)
        REFERENCES ehr.cutover_plan(tenant_id, id)
);

CREATE TABLE ehr.feedback_record (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    reporter_principal_id uuid,
    category text NOT NULL,
    severity text NOT NULL CHECK (
        severity IN ('suggestion', 'low', 'medium', 'high', 'critical')
    ),
    summary text NOT NULL,
    module_group text,
    status text NOT NULL CHECK (
        status IN ('received', 'triage', 'planned',
                   'implemented', 'declined', 'closed')
    ),
    owner_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    resolution text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, reporter_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, owner_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.migration_reconciliation (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    cutover_id uuid,
    source_system text NOT NULL,
    target_system text NOT NULL,
    entity_type text NOT NULL,
    source_count bigint,
    target_count bigint,
    exact_match_count bigint,
    mismatch_count bigint,
    unresolved_count bigint,
    semantic_status text NOT NULL CHECK (
        semantic_status IN ('pending', 'matched', 'partial',
                            'failed', 'accepted-risk')
    ),
    reconciliation_report_sha256 bytea,
    reconciled_by uuid,
    reconciled_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, cutover_id)
        REFERENCES ehr.cutover_plan(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.hypercare_issue (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    cutover_id uuid,
    issue_category text NOT NULL,
    severity text NOT NULL CHECK (
        severity IN ('low', 'medium', 'high', 'critical')
    ),
    summary text NOT NULL,
    patient_safety_impact boolean NOT NULL DEFAULT false,
    status text NOT NULL CHECK (
        status IN ('open', 'investigating', 'mitigated',
                   'resolved', 'accepted-risk')
    ),
    owner_id uuid,
    change_request_id uuid,
    detected_at timestamptz NOT NULL DEFAULT now(),
    resolved_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, cutover_id)
        REFERENCES ehr.cutover_plan(tenant_id, id),
    FOREIGN KEY (tenant_id, owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, change_request_id)
        REFERENCES ehr.change_request(tenant_id, id),
    CHECK (
        patient_safety_impact = false
        OR status IN ('resolved', 'accepted-risk', 'mitigated')
    )
);

CREATE INDEX change_request_status_idx
    ON ehr.change_request(tenant_id, status, scheduled_at);
CREATE INDEX release_environment_status_idx
    ON ehr.release(tenant_id, environment, status);
CREATE INDEX training_principal_status_idx
    ON ehr.training_record(tenant_id, principal_id, status);
CREATE INDEX cutover_status_idx
    ON ehr.cutover_plan(tenant_id, status, planned_at);
CREATE INDEX requirement_module_status_idx
    ON ehr.requirement(tenant_id, module_group, status);
CREATE INDEX test_evidence_status_idx
    ON ehr.test_evidence(tenant_id, test_type, status);
CREATE INDEX nfr_status_idx
    ON ehr.nfr_measurement(tenant_id, category, status);
CREATE INDEX production_gate_status_idx
    ON ehr.production_gate(tenant_id, gate_status);
CREATE INDEX migration_reconciliation_status_idx
    ON ehr.migration_reconciliation(
        tenant_id, semantic_status, reconciled_at
    );
CREATE INDEX hypercare_status_idx
    ON ehr.hypercare_issue(tenant_id, status, severity);

CREATE OR REPLACE FUNCTION ehr.prevent_validation_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'approved validation and production evidence is immutable';
END
$$;

CREATE TRIGGER test_evidence_terminal_append_only
BEFORE UPDATE OR DELETE ON ehr.test_evidence
FOR EACH ROW
WHEN (OLD.status IN ('passed', 'failed', 'waived'))
EXECUTE FUNCTION ehr.prevent_validation_mutation();

CREATE TRIGGER nfr_terminal_append_only
BEFORE UPDATE OR DELETE ON ehr.nfr_measurement
FOR EACH ROW
WHEN (OLD.status IN ('passed', 'failed', 'accepted-risk'))
EXECUTE FUNCTION ehr.prevent_validation_mutation();

CREATE TRIGGER production_gate_terminal_append_only
BEFORE UPDATE OR DELETE ON ehr.production_gate
FOR EACH ROW
WHEN (OLD.gate_status IN ('approved', 'denied', 'waived'))
EXECUTE FUNCTION ehr.prevent_validation_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'change_request',
        'release',
        'training_record',
        'cutover_plan',
        'requirement',
        'test_evidence',
        'nfr_measurement',
        'production_gate',
        'feedback_record',
        'migration_reconciliation',
        'hypercare_issue'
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
