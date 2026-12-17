\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-virtual-hospital', 'Virtual Hospital Tenant', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'virtual-learner',
    'Virtual Learner', 'active'
)
RETURNING id AS learner_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'virtual-instructor',
    'Virtual Instructor', 'active'
)
RETURNING id AS instructor_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.virtual_scenario (
    tenant_id, slug, title, specialty, complexity,
    status, owner_id
)
VALUES (
    :'tenant_id', 'test-sepsis', 'Test Sepsis Scenario',
    'critical-care', 'high', 'approved', :'instructor_id'
)
RETURNING id AS scenario_id \gset

INSERT INTO ehr.virtual_scenario_version (
    tenant_id, scenario_id, version, scenario_payload,
    expected_findings, learning_objectives, safety_rules,
    status, effective_from, approved_by, approved_at
)
VALUES (
    :'tenant_id', :'scenario_id', '1.0.0',
    '{"fictional":true,"vitals":{"hr":118,"sbp":88}}',
    '[{"finding":"hypotension"}]',
    '[{"objective":"recognize-sepsis"}]',
    '{"phi":false,"realPatientIds":false}',
    'active', now(), :'instructor_id', now()
)
RETURNING id AS scenario_version_id \gset

INSERT INTO ehr.virtual_encounter (
    tenant_id, learner_principal_id, instructor_principal_id,
    scenario_version_id, fictional_mrn, fiction_certification,
    phi_guard_result, fictional_demographics,
    adpie_stage, status
)
VALUES (
    :'tenant_id', :'learner_id', :'instructor_id',
    :'scenario_version_id', 'FICT-TEST-001', true,
    '{"status":"passed","findings":[]}',
    '{"initials":"FT","age":42,"sex":"unknown"}',
    'assessment', 'active'
)
RETURNING id AS virtual_encounter_id \gset

INSERT INTO ehr.adpie_transition (
    tenant_id, virtual_encounter_id, from_stage, to_stage,
    transition_reason, evidence, performed_by
)
VALUES (
    :'tenant_id', :'virtual_encounter_id', 'assessment',
    'diagnosis', 'Assessment completed',
    '{"finding":"hypotension"}', :'learner_id'
);

INSERT INTO ehr.virtual_sbar_handoff (
    tenant_id, virtual_encounter_id, situation, background,
    assessment, recommendation, chart_fact_coverage,
    matched_chart_facts, missing_chart_facts, status,
    score, performed_by, evaluated_by
)
VALUES (
    :'tenant_id', :'virtual_encounter_id',
    'Hypotensive fictional patient',
    'Test scenario', 'Sepsis concern',
    'Escalate and reassess',
    0.8000,
    '[{"fact":"SBP 88"}]',
    '[]', 'evaluated', 80.00,
    :'learner_id', :'instructor_id'
);

INSERT INTO ehr.virtual_mar_drill (
    tenant_id, virtual_encounter_id, drill_type,
    right_patient_verified, right_medication_verified,
    right_dose_verified, right_route_verified,
    right_time_verified, response, outcome,
    findings, performed_by
)
VALUES (
    :'tenant_id', :'virtual_encounter_id', 'five-rights',
    true, true, true, true, true,
    'stop-near-miss', 'correct',
    '{"trap":"wrong-patient"}', :'learner_id'
);

INSERT INTO ehr.virtual_deterioration_drill (
    tenant_id, virtual_encounter_id, drill_type,
    cues, required_actions, unsafe_actions,
    selected_actions, outcome, performed_by
)
VALUES (
    :'tenant_id', :'virtual_encounter_id',
    'sepsis-hypotension',
    '{"sbp":88,"lactate":4.2}',
    '["escalate","repeat-lactate"]',
    '["delay-escalation"]',
    '["escalate","repeat-lactate"]',
    'correct', :'learner_id'
);

INSERT INTO ehr.virtual_debrief (
    tenant_id, virtual_encounter_id, overall_score,
    readiness_tier, strengths, critical_mistakes,
    human_review_required, reviewed_by, reviewed_at,
    status
)
VALUES (
    :'tenant_id', :'virtual_encounter_id', 88.00,
    'Shift Ready', '[{"strength":"recognize-cues"}]',
    '[]', true, :'instructor_id', now(), 'accepted'
);

UPDATE ehr.virtual_encounter
SET adpie_stage = 'completed',
    status = 'completed',
    completed_at = now(),
    debrief_score = '{"overall":88}'
WHERE id = :'virtual_encounter_id';

\set ON_ERROR_STOP off
SAVEPOINT completed_virtual_mutation;
UPDATE ehr.virtual_encounter
SET adpie_stage = 'assessment';
ROLLBACK TO SAVEPOINT completed_virtual_mutation;
\set ON_ERROR_STOP on

ROLLBACK;
