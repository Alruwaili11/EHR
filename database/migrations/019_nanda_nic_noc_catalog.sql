BEGIN;

CREATE TABLE ehr.nursing_taxonomy_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    taxonomy text NOT NULL CHECK (
        taxonomy IN ('NANDA-I', 'NIC', 'NOC')
    ),
    release_name text NOT NULL,
    release_version text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'validated', 'approved',
                   'active', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    source_url text,
    license_terms text,
    provenance jsonb NOT NULL DEFAULT '{}',
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, taxonomy, release_name, release_version),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.nanda_diagnosis (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    taxonomy_release_id uuid NOT NULL,
    code text,
    label text NOT NULL,
    domain text,
    class text,
    definition text,
    related_factors jsonb NOT NULL DEFAULT '[]',
    risk_factors jsonb NOT NULL DEFAULT '[]',
    defining_characteristics jsonb NOT NULL DEFAULT '[]',
    is_active boolean NOT NULL DEFAULT true,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, taxonomy_release_id, label),
    FOREIGN KEY (tenant_id, taxonomy_release_id)
        REFERENCES ehr.nursing_taxonomy_release(tenant_id, id)
);

CREATE TABLE ehr.nic_intervention (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    taxonomy_release_id uuid NOT NULL,
    code text,
    label text NOT NULL,
    definition text,
    activities jsonb NOT NULL DEFAULT '[]',
    is_active boolean NOT NULL DEFAULT true,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, taxonomy_release_id, label),
    FOREIGN KEY (tenant_id, taxonomy_release_id)
        REFERENCES ehr.nursing_taxonomy_release(tenant_id, id)
);

CREATE TABLE ehr.noc_outcome (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    taxonomy_release_id uuid NOT NULL,
    code text,
    label text NOT NULL,
    definition text,
    indicators jsonb NOT NULL DEFAULT '[]',
    scales jsonb NOT NULL DEFAULT '[]',
    is_active boolean NOT NULL DEFAULT true,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, taxonomy_release_id, label),
    FOREIGN KEY (tenant_id, taxonomy_release_id)
        REFERENCES ehr.nursing_taxonomy_release(tenant_id, id)
);

CREATE TABLE ehr.nanda_nic_noc_mapping (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    nanda_diagnosis_id uuid,
    nic_intervention_id uuid,
    noc_outcome_id uuid,
    evidence_grade text,
    evidence_source text,
    clinical_notes text,
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'retired')
    ),
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, nanda_diagnosis_id)
        REFERENCES ehr.nanda_diagnosis(tenant_id, id),
    FOREIGN KEY (tenant_id, nic_intervention_id)
        REFERENCES ehr.nic_intervention(tenant_id, id),
    FOREIGN KEY (tenant_id, noc_outcome_id)
        REFERENCES ehr.noc_outcome(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        nanda_diagnosis_id IS NOT NULL
        OR nic_intervention_id IS NOT NULL
        OR noc_outcome_id IS NOT NULL
    )
);

CREATE TABLE ehr.care_plan_draft (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    virtual_encounter_id uuid,
    patient_id uuid,
    encounter_id uuid,
    draft_type text NOT NULL CHECK (
        draft_type IN ('virtual-education', 'clinical-assistance')
    ),
    nanda_diagnosis_id uuid,
    nic_intervention_ids uuid[] NOT NULL DEFAULT '{}',
    noc_outcome_ids uuid[] NOT NULL DEFAULT '{}',
    pes_statement text,
    rationale text,
    evaluation text,
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-review', 'accepted',
                   'edited', 'rejected', 'entered-in-error')
    ),
    human_review_required boolean NOT NULL DEFAULT true,
    created_by uuid,
    reviewed_by uuid,
    reviewed_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, virtual_encounter_id)
        REFERENCES ehr.virtual_encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id)
        REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id)
        REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, nanda_diagnosis_id)
        REFERENCES ehr.nanda_diagnosis(tenant_id, id),
    FOREIGN KEY (tenant_id, created_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        draft_type <> 'clinical-assistance'
        OR patient_id IS NOT NULL
    ),
    CHECK (
        human_review_required = false
        OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

CREATE INDEX nanda_diagnosis_search_idx
    ON ehr.nanda_diagnosis USING GIN (
        to_tsvector(
            'english',
            coalesce(label, '') || ' ' || coalesce(definition, '')
        )
    );
CREATE INDEX nic_intervention_search_idx
    ON ehr.nic_intervention USING GIN (
        to_tsvector(
            'english',
            coalesce(label, '') || ' ' || coalesce(definition, '')
        )
    );
CREATE INDEX noc_outcome_search_idx
    ON ehr.noc_outcome USING GIN (
        to_tsvector(
            'english',
            coalesce(label, '') || ' ' || coalesce(definition, '')
        )
    );
CREATE INDEX care_plan_draft_context_idx
    ON ehr.care_plan_draft(
        tenant_id, draft_type, status, created_at DESC
    );

CREATE OR REPLACE FUNCTION ehr.prevent_care_plan_draft_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'reviewed care-plan drafts are immutable';
END
$$;

CREATE TRIGGER care_plan_draft_reviewed_append_only
BEFORE UPDATE OR DELETE ON ehr.care_plan_draft
FOR EACH ROW
WHEN (OLD.status IN ('accepted', 'edited', 'rejected', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_care_plan_draft_mutation();

CREATE OR REPLACE FUNCTION ehr.search_nanda_diagnoses(
    p_tenant_id uuid,
    p_query text DEFAULT NULL,
    p_limit integer DEFAULT 20,
    p_offset integer DEFAULT 0
)
RETURNS TABLE (
    id uuid,
    code text,
    label text,
    domain text,
    class text,
    definition text,
    total_count bigint
)
LANGUAGE sql
STABLE
AS $$
    WITH candidates AS (
        SELECT nd.*
        FROM ehr.nanda_diagnosis nd
        WHERE nd.tenant_id = p_tenant_id
          AND nd.is_active = true
          AND (
              p_query IS NULL
              OR nd.label ILIKE '%' || p_query || '%'
              OR coalesce(nd.definition, '') ILIKE '%' || p_query || '%'
              OR ehr.similarity(nd.label, p_query) > 0.25
          )
    )
    SELECT
        c.id,
        c.code,
        c.label,
        c.domain,
        c.class,
        c.definition,
        count(*) OVER () AS total_count
    FROM candidates c
    ORDER BY c.label
    LIMIT GREATEST(1, LEAST(coalesce(p_limit, 20), 100))
    OFFSET GREATEST(coalesce(p_offset, 0), 0)
$$;

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'nursing_taxonomy_release',
        'nanda_diagnosis',
        'nic_intervention',
        'noc_outcome',
        'nanda_nic_noc_mapping',
        'care_plan_draft'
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

GRANT EXECUTE ON FUNCTION ehr.search_nanda_diagnoses(
    uuid, text, integer, integer
) TO ehr_app;

COMMIT;
