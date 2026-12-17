\set ON_ERROR_STOP on

BEGIN;

INSERT INTO ehr.tenant (slug, legal_name, residency_region, status)
VALUES ('tenant-governance-kl', 'Governance KL', 'us-east', 'active')
RETURNING id AS tenant_id \gset

INSERT INTO ehr.facility (tenant_id, code, name, timezone, country_code, status)
VALUES (:'tenant_id', 'KL-1', 'Governance Facility', 'America/New_York', 'US', 'active')
RETURNING id AS facility_id \gset

INSERT INTO ehr.principal (
    tenant_id, issuer, subject, display_name, status
)
VALUES (
    :'tenant_id', 'https://idp.example.test', 'governance-clinician',
    'Governance Clinician', 'active'
)
RETURNING id AS principal_id \gset

INSERT INTO ehr.patient (tenant_id, birth_date, record_status)
VALUES (:'tenant_id', '1965-03-30', 'active')
RETURNING id AS patient_id \gset

INSERT INTO ehr.encounter (
    tenant_id, facility_id, patient_id, encounter_class, status, started_at
)
VALUES (
    :'tenant_id', :'facility_id', :'patient_id', 'ambulatory',
    'in-progress', now()
)
RETURNING id AS encounter_id \gset

SET LOCAL ROLE ehr_app;
SELECT set_config('ehr.tenant_id', :'tenant_id', true);

INSERT INTO ehr.risk_analysis (
    tenant_id, analysis_name, scope, methodology, status,
    risk_owner_id, reviewer_id, approved_at, expires_at,
    findings, evidence_references, version
)
VALUES (
    :'tenant_id', 'Core clinical risk analysis',
    '{"scope":"ehr-clinical"}', 'NIST-aligned',
    'approved', :'principal_id', :'principal_id', now(),
    now() + interval '1 year',
    '[{"risk":"lost-audit-event","rating":"high"}]',
    '[{"control":"immutable-sink"}]', '1.0.0'
);

INSERT INTO ehr.security_incident (
    tenant_id, incident_number, incident_type, severity, status,
    detected_at, affected_patient_count, summary_safe,
    incident_owner_id
)
VALUES (
    :'tenant_id', 'SEC-TEST-001', 'unauthorized-access',
    'high', 'reported', now(), 1,
    'Test security incident', :'principal_id'
)
RETURNING id AS incident_id \gset

INSERT INTO ehr.breach_assessment (
    tenant_id, incident_id, assessment_type, jurisdiction,
    affected_individual_count, assessment_basis,
    risk_determination, notification_status,
    assessment_owner_id
)
VALUES (
    :'tenant_id', :'incident_id', 'breach-risk',
    'US', 1, '{"minimumNecessary":true}',
    'pending', 'pending', :'principal_id'
);

INSERT INTO ehr.part2_segment (
    tenant_id, patient_id, encounter_id, sensitive_category,
    segregation_status, redisclosure_notice, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id', 'sud',
    'segmented', 'Redisclosure prohibited without consent',
    'active'
);

INSERT INTO ehr.patient_safety_event (
    tenant_id, patient_id, encounter_id, event_category,
    event_type, severity, occurred_at, reporter_principal_id,
    reporter_anonymous, summary_safe, status
)
VALUES (
    :'tenant_id', :'patient_id', :'encounter_id',
    'medication', 'wrong-patient-risk', 'near-miss',
    now(), :'principal_id', true,
    'Near-miss caught before administration', 'reported'
)
RETURNING id AS safety_event_id \gset

INSERT INTO ehr.root_cause_analysis (
    tenant_id, safety_event_id, rca_status,
    facilitator_id, contributors, causal_factors, action_plan
)
VALUES (
    :'tenant_id', :'safety_event_id', 'in-progress',
    :'principal_id',
    '[{"role":"nurse"}]',
    '[{"factor":"workflow-interruption"}]',
    '[{"action":"review-alert-order"}]'
);

INSERT INTO ehr.safer_evidence (
    tenant_id, guide_domain, practice_code, practice_title,
    evidence_grade, evidence, attestation_status,
    attested_by, attested_at, next_review_at
)
VALUES (
    :'tenant_id', 'Patient identification',
    'PID-001', 'Two identifiers for high-risk action',
    'high', '[{"evidence":"test-case-suite"}]',
    'attested', :'principal_id', now(),
    now() + interval '1 year'
);

INSERT INTO ehr.cds_rule_release (
    tenant_id, rule_id, rule_version, feature_type,
    intended_use, status, device_boundary,
    clinical_owner_id, safety_owner_id, approved_by,
    approved_at, effective_from, limitations
)
VALUES (
    :'tenant_id', 'PEDS-DOSE-001', '1.0.0',
    'evidence-based', 'Support pediatric dose review',
    'approved', 'non-device-cds-assessment',
    :'principal_id', :'principal_id', :'principal_id',
    now(), now(), '[{"limitation":"requires-verified-weight"}]'
);

INSERT INTO ehr.ai_model_release (
    tenant_id, model_id, model_version, prompt_version,
    feature_type, intended_use, status, device_boundary,
    bias_evaluation, safety_evaluation, phi_redaction_policy,
    human_review_required, approved_by
)
VALUES (
    :'tenant_id', 'ambient-note-test', '1.0.0', '1.0.0',
    'ambient-documentation', 'Draft structured documentation',
    'approved', 'not-assessed',
    '{"status":"evaluated"}',
    '{"status":"evaluated","humanReview":"required"}',
    'default-redaction-policy', true, :'principal_id'
);

INSERT INTO ehr.ai_generated_output (
    tenant_id, patient_id, encounter_id, model_release_id,
    source_resource_ids, source_data_hash, output_status,
    clinically_significant_flag, redaction_audit,
    correlation_id
)
SELECT
    :'tenant_id', :'patient_id', :'encounter_id', id,
    '["test-resource"]', decode(repeat('30', 32), 'hex'),
    'pending-review', false,
    '{"phi": "redacted"}', gen_random_uuid()
FROM ehr.ai_model_release
WHERE tenant_id = :'tenant_id';

ROLLBACK;
