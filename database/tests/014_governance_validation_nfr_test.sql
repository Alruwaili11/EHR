\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-governance-qrs', 'Governance QRS', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'QRS-1', 'Governance Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'governance-owner',
    'Governance Owner', 'active'
)
RETURNING id AS principal_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.change_request (
    tenant_id, change_number, title, description,
    change_type, risk_level, status, requested_by,
    rollback_plan, evidence_references
)
VALUES (
    :'tenant_id', 'CHG-TEST-001', 'Test clinical configuration',
    'Controlled test change', 'clinical-rule', 'high',
    'approved', :'principal_id',
    '{"plan":"disable-change"}',
    '[{"evidence":"test-plan"}]'
);

INSERT INTO ehr.release (
    tenant_id, release_version, environment, status,
    git_commit, change_request_ids, deployed_by
)
VALUES (
    :'tenant_id', '1.0.0-test', 'staging', 'approved',
    'testcommit', '["CHG-TEST-001"]', :'principal_id'
)
RETURNING id AS release_id \gset

INSERT INTO ehr.requirement (
    tenant_id, requirement_key, module_group, requirement_text,
    requirement_type, priority, status, owner_id, version
)
VALUES (
    :'tenant_id', 'REQ-NFR-AVAIL-001', 'S',
    'Core clinical read/write services meet the approved availability objective.',
    'nfr', 'must', 'approved', :'principal_id', '1.0.0'
)
RETURNING id AS requirement_id \gset

INSERT INTO ehr.test_evidence (
    tenant_id, requirement_id, test_suite, test_case,
    test_type, environment, status, result_summary,
    executed_at, executed_by
)
VALUES (
    :'tenant_id', :'requirement_id', 'load-suite',
    'Core write latency', 'load', 'staging',
    'passed', 'p95 within approved target',
    now(), :'principal_id'
);

INSERT INTO ehr.nfr_measurement (
    tenant_id, category, metric_name, target_value,
    measured_value, unit, environment, status,
    measured_at, accepted_by
)
VALUES (
    :'tenant_id', 'availability', 'monthly-availability',
    '99.95%', '99.97%', 'percent', 'staging',
    'passed', now(), :'principal_id'
);

INSERT INTO ehr.cutover_plan (
    tenant_id, facility_id, cutover_name, planned_at,
    status, source_systems, target_state,
    stop_criteria, rollback_criteria, rollback_plan,
    go_no_go_owner_id
)
VALUES (
    :'tenant_id', :'facility_id', 'Test Facility Cutover',
    now() + interval '7 days', 'approved',
    '[{"system":"legacy-test"}]',
    '{"system":"ehr-test"}',
    '[{"criterion":"data-reconciliation-failed"}]',
    '[{"criterion":"safety-critical-defect"}]',
    '{"action":"restore-legacy-routing"}',
    :'principal_id'
)
RETURNING id AS cutover_id \gset

INSERT INTO ehr.migration_reconciliation (
    tenant_id, cutover_id, source_system, target_system,
    entity_type, source_count, target_count,
    exact_match_count, mismatch_count, unresolved_count,
    semantic_status, reconciled_by
)
VALUES (
    :'tenant_id', :'cutover_id', 'Legacy Test',
    'EHR Test', 'Patient', 1000, 998,
    995, 3, 2, 'matched', :'principal_id'
);

INSERT INTO ehr.production_gate (
    tenant_id, gate_name, gate_owner, gate_status,
    criteria, evidence_references, approver_id,
    approved_at, release_id, cutover_id
)
VALUES (
    :'tenant_id', 'Clinical Safety Gate', 'Clinical leadership',
    'approved', '[{"criterion":"safety-tests-passed"}]',
    '[{"evidence":"traceability-report"}]',
    :'principal_id', now(), :'release_id', :'cutover_id'
);

INSERT INTO ehr.hypercare_issue (
    tenant_id, cutover_id, issue_category, severity,
    summary, patient_safety_impact, status,
    owner_id
)
VALUES (
    :'tenant_id', :'cutover_id', 'interface',
    'low', 'Test non-clinical interface delay',
    false, 'resolved', :'principal_id'
);

INSERT INTO ehr.feedback_record (
    tenant_id, reporter_principal_id, category,
    severity, summary, module_group, status
)
VALUES (
    :'tenant_id', :'principal_id', 'usability',
    'medium', 'Test navigation feedback',
    'I', 'received'
);

\set ON_ERROR_STOP off
SAVEPOINT approved_gate_mutation;
UPDATE ehr.production_gate
SET gate_status = 'denied';
ROLLBACK TO SAVEPOINT approved_gate_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
