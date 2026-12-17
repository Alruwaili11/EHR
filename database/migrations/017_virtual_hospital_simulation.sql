BEGIN;

CREATE TABLE ehr.virtual_scenario (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    slug text NOT NULL,
    title text NOT NULL,
    specialty text,
    complexity text,
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'retired')
    ),
    owner_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, slug),
    FOREIGN KEY (tenant_id, owner_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.virtual_scenario_version (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    scenario_id uuid NOT NULL,
    version text NOT NULL,
    scenario_payload jsonb NOT NULL DEFAULT '{}',
    expected_findings jsonb NOT NULL DEFAULT '[]',
    learning_objectives jsonb NOT NULL DEFAULT '[]',
    safety_rules jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, scenario_id, version),
    FOREIGN KEY (tenant_id, scenario_id)
        REFERENCES ehr.virtual_scenario(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.virtual_encounter (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    learner_principal_id uuid NOT NULL,
    instructor_principal_id uuid,
    scenario_version_id uuid,
    fictional_mrn text NOT NULL,
    fictional_demographics jsonb NOT NULL DEFAULT '{}',
    fiction_certification boolean NOT NULL DEFAULT false,
    phi_guard_result jsonb NOT NULL DEFAULT '{}',
    adpie_stage text NOT NULL CHECK (
        adpie_stage IN ('assessment', 'diagnosis', 'planning',
                        'implementation', 'evaluation', 'feedback',
                        'completed')
    ),
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'submitted',
                   'completed', 'cancelled')
    ),
    started_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    debrief_score jsonb,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, fictional_mrn),
    FOREIGN KEY (tenant_id, learner_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, instructor_principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, scenario_version_id)
        REFERENCES ehr.virtual_scenario_version(tenant_id, id),
    CHECK (
        fiction_certification = true
        AND fictional_mrn LIKE 'FICT-%'
    )
);

CREATE TABLE ehr.adpie_transition (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid NOT NULL,
    from_stage text NOT NULL,
    to_stage text NOT NULL,
    transition_reason text,
    evidence jsonb NOT NULL DEFAULT '{}',
    performed_by uuid NOT NULL,
    performed_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, performed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.virtual_sbar_handoff (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid NOT NULL,
    situation text,
    background text,
    assessment text,
    recommendation text,
    chart_fact_coverage numeric(5,4),
    matched_chart_facts jsonb NOT NULL DEFAULT '[]',
    missing_chart_facts jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('draft', 'submitted', 'evaluated', 'entered-in-error')
    ),
    score numeric(5,2),
    performed_by uuid NOT NULL,
    evaluated_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, performed_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, evaluated_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        chart_fact_coverage IS NULL
        OR chart_fact_coverage BETWEEN 0 AND 1
    )
);

CREATE TABLE ehr.virtual_mar_drill (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid NOT NULL,
    drill_type text NOT NULL CHECK (
        drill_type IN ('wrong-patient', 'five-rights',
                       'high-alert', 'concentrated-electrolyte',
                       'clean-verification')
    ),
    right_patient_verified boolean NOT NULL DEFAULT false,
    right_medication_verified boolean NOT NULL DEFAULT false,
    right_dose_verified boolean NOT NULL DEFAULT false,
    right_route_verified boolean NOT NULL DEFAULT false,
    right_time_verified boolean NOT NULL DEFAULT false,
    response text NOT NULL CHECK (
        response IN ('administer', 'stop-near-miss',
                     'hold', 'escalate')
    ),
    outcome text NOT NULL CHECK (
        outcome IN ('correct', 'incorrect', 'partial')
    ),
    findings jsonb NOT NULL DEFAULT '{}',
    performed_by uuid NOT NULL,
    performed_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, performed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.virtual_deterioration_drill (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid NOT NULL,
    drill_type text NOT NULL CHECK (
        drill_type IN ('sepsis-hypotension',
                       'opioid-respiratory-depression',
                       'hypoglycemia')
    ),
    cues jsonb NOT NULL DEFAULT '{}',
    required_actions jsonb NOT NULL DEFAULT '[]',
    unsafe_actions jsonb NOT NULL DEFAULT '[]',
    selected_actions jsonb NOT NULL DEFAULT '[]',
    outcome text NOT NULL CHECK (
        outcome IN ('correct', 'incorrect', 'partial')
    ),
    performed_by uuid NOT NULL,
    performed_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, performed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.virtual_debrief (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid NOT NULL,
    overall_score numeric(5,2),
    readiness_tier text,
    strengths jsonb NOT NULL DEFAULT '[]',
    critical_mistakes jsonb NOT NULL DEFAULT '[]',
    instructor_feedback text,
    ai_assessment jsonb NOT NULL DEFAULT '{}',
    human_review_required boolean NOT NULL DEFAULT true,
    reviewed_by uuid,
    reviewed_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-review', 'accepted',
                   'entered-in-error')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        human_review_required = false
        OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

CREATE INDEX virtual_encounter_learner_status_idx
    ON ehr.virtual_encounter(
        tenant_id, learner_principal_id, status, started_at DESC
    );
CREATE INDEX virtual_sbar_encounter_idx
    ON ehr.virtual_sbar_handoff(
        tenant_id, virtual_encounter_id, status
    );
CREATE INDEX virtual_mar_drill_encounter_idx
    ON ehr.virtual_mar_drill(
        tenant_id, virtual_encounter_id, performed_at DESC
    );
CREATE INDEX virtual_deterioration_encounter_idx
    ON ehr.virtual_deterioration_drill(
        tenant_id, virtual_encounter_id, performed_at DESC
    );
CREATE INDEX virtual_debrief_encounter_idx
    ON ehr.virtual_debrief(
        tenant_id, virtual_encounter_id, status
    );

CREATE OR REPLACE FUNCTION ehr.prevent_virtual_hospital_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'completed virtual simulation evidence is immutable';
END
$$;

CREATE TRIGGER virtual_encounter_completed_append_only
BEFORE UPDATE OR DELETE ON ehr.virtual_encounter
FOR EACH ROW
WHEN (OLD.status IN ('completed', 'cancelled'))
EXECUTE FUNCTION ehr.prevent_virtual_hospital_mutation();

CREATE TRIGGER virtual_sbar_evaluated_append_only
BEFORE UPDATE OR DELETE ON ehr.virtual_sbar_handoff
FOR EACH ROW
WHEN (OLD.status IN ('evaluated', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_virtual_hospital_mutation();

CREATE TRIGGER virtual_mar_drill_append_only
BEFORE UPDATE OR DELETE ON ehr.virtual_mar_drill
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_virtual_hospital_mutation();

CREATE TRIGGER virtual_deterioration_append_only
BEFORE UPDATE OR DELETE ON ehr.virtual_deterioration_drill
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_virtual_hospital_mutation();

CREATE TRIGGER virtual_debrief_append_only
BEFORE UPDATE OR DELETE ON ehr.virtual_debrief
FOR EACH ROW
WHEN (OLD.status IN ('accepted', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_virtual_hospital_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'virtual_scenario',
        'virtual_scenario_version',
        'virtual_encounter',
        'adpie_transition',
        'virtual_sbar_handoff',
        'virtual_mar_drill',
        'virtual_deterioration_drill',
        'virtual_debrief'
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
