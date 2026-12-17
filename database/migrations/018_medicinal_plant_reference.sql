BEGIN;

CREATE TABLE ehr.medicinal_plant_source (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    source_name text NOT NULL,
    source_type text NOT NULL CHECK (
        source_type IN ('textbook', 'peer-reviewed', 'regulatory',
                        'publisher', 'internal', 'ai-extracted')
    ),
    source_url text,
    license_terms text,
    release_name text,
    effective_from timestamptz,
    effective_to timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'validated', 'active', 'retired')
    ),
    provenance jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, source_name, release_name)
);

CREATE TABLE ehr.medicinal_plant_monograph (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    slug text NOT NULL,
    common_name text NOT NULL,
    scientific_name text,
    botanical_family text,
    description text,
    traditional_history text,
    origin text,
    growing_conditions text,
    active_constituents jsonb NOT NULL DEFAULT '[]',
    pharmacology jsonb NOT NULL DEFAULT '{}',
    benefits jsonb NOT NULL DEFAULT '[]',
    side_effects jsonb NOT NULL DEFAULT '[]',
    contraindications jsonb NOT NULL DEFAULT '[]',
    safety jsonb NOT NULL DEFAULT '{}',
    systems text[] NOT NULL DEFAULT '{}',
    preparations text[] NOT NULL DEFAULT '{}',
    evidence_grade text,
    source_id uuid,
    source_files text[] NOT NULL DEFAULT '{}',
    search_text text,
    is_active boolean NOT NULL DEFAULT true,
    source_kind text NOT NULL CHECK (
        source_kind IN ('import', 'admin', 'licensed', 'migration')
    ),
    created_by uuid,
    updated_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, slug),
    FOREIGN KEY (tenant_id, source_id)
        REFERENCES ehr.medicinal_plant_source(tenant_id, id),
    FOREIGN KEY (tenant_id, created_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, updated_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.medicinal_plant_alias (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    plant_monograph_id uuid NOT NULL,
    alias_type text NOT NULL CHECK (
        alias_type IN ('common', 'scientific', 'synonym',
                       'historical', 'search-term')
    ),
    alias_text text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('active', 'inactive', 'retired')
    ),
    source_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, plant_monograph_id, alias_type, alias_text),
    FOREIGN KEY (tenant_id, plant_monograph_id)
        REFERENCES ehr.medicinal_plant_monograph(tenant_id, id),
    FOREIGN KEY (tenant_id, source_id)
        REFERENCES ehr.medicinal_plant_source(tenant_id, id)
);

CREATE TABLE ehr.herb_drug_interaction_release (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    release_name text NOT NULL,
    release_version text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'clinical-review', 'approved',
                   'active', 'suspended', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    evidence_summary text,
    limitations jsonb NOT NULL DEFAULT '[]',
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, release_name, release_version),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.herb_drug_interaction (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    release_id uuid NOT NULL,
    plant_monograph_id uuid,
    drug_monograph_id uuid,
    herb_name text,
    drug_name text,
    interaction_severity text NOT NULL CHECK (
        interaction_severity IN ('unknown', 'theoretical',
                                  'possible', 'probable', 'major')
    ),
    interaction_kind text NOT NULL CHECK (
        interaction_kind IN ('pharmacokinetic', 'pharmacodynamic',
                             'bleeding', 'sedation', 'hepatic',
                             'hypoglycemic', 'hypertensive',
                             'serotonergic', 'other')
    ),
    evidence_grade text,
    evidence_summary text,
    clinical_effect text,
    patient_caution text,
    source_references jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'active',
                   'disputed', 'retired')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, release_id)
        REFERENCES ehr.herb_drug_interaction_release(tenant_id, id),
    FOREIGN KEY (tenant_id, plant_monograph_id)
        REFERENCES ehr.medicinal_plant_monograph(tenant_id, id),
    FOREIGN KEY (tenant_id, drug_monograph_id)
        REFERENCES ehr.drug_monograph(tenant_id, id),
    CHECK (
        plant_monograph_id IS NOT NULL
        OR herb_name IS NOT NULL
    ),
    CHECK (
        drug_monograph_id IS NOT NULL
        OR drug_name IS NOT NULL
    )
);

CREATE TABLE ehr.medicinal_plant_revision (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    plant_monograph_id uuid NOT NULL,
    revision_number integer NOT NULL CHECK (revision_number > 0),
    action text NOT NULL CHECK (
        action IN ('create', 'update', 'import',
                   'deactivate', 'restore', 'entered-in-error')
    ),
    before_data jsonb,
    after_data jsonb NOT NULL,
    changed_fields text[] NOT NULL DEFAULT '{}',
    note text,
    actor_principal_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, plant_monograph_id, revision_number),
    FOREIGN KEY (tenant_id, plant_monograph_id)
        REFERENCES ehr.medicinal_plant_monograph(tenant_id, id),
    FOREIGN KEY (tenant_id, actor_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE INDEX medicinal_plant_name_trgm_idx
    ON ehr.medicinal_plant_monograph USING GIN (
        common_name gin_trgm_ops
    );
CREATE INDEX medicinal_plant_alias_trgm_idx
    ON ehr.medicinal_plant_alias USING GIN (
        alias_text gin_trgm_ops
    );
CREATE INDEX medicinal_plant_search_idx
    ON ehr.medicinal_plant_monograph USING GIN (
        to_tsvector('english', coalesce(search_text, ''))
    );
CREATE INDEX medicinal_plant_active_system_idx
    ON ehr.medicinal_plant_monograph(
        tenant_id, is_active
    );
CREATE INDEX herb_drug_interaction_release_status_idx
    ON ehr.herb_drug_interaction_release(
        tenant_id, status, effective_from
    );
CREATE INDEX herb_drug_interaction_lookup_idx
    ON ehr.herb_drug_interaction(
        tenant_id, release_id, plant_monograph_id, drug_monograph_id
    );
CREATE INDEX medicinal_plant_revision_idx
    ON ehr.medicinal_plant_revision(
        tenant_id, plant_monograph_id, revision_number DESC
    );

CREATE OR REPLACE FUNCTION ehr.prevent_medicinal_plant_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'medicinal plant revisions are immutable';
END
$$;

CREATE TRIGGER medicinal_plant_revision_append_only
BEFORE UPDATE OR DELETE ON ehr.medicinal_plant_revision
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_medicinal_plant_mutation();

CREATE OR REPLACE FUNCTION ehr.search_medicinal_plant_monographs(
    p_tenant_id uuid,
    p_query text DEFAULT NULL,
    p_system text DEFAULT NULL,
    p_limit integer DEFAULT 20,
    p_offset integer DEFAULT 0
)
RETURNS TABLE (
    id uuid,
    slug text,
    common_name text,
    scientific_name text,
    evidence_grade text,
    systems text[],
    total_count bigint
)
LANGUAGE sql
STABLE
AS $$
    WITH candidates AS (
        SELECT dm.*
        FROM ehr.medicinal_plant_monograph dm
        WHERE dm.tenant_id = p_tenant_id
          AND dm.is_active = true
          AND (p_system IS NULL OR p_system = ANY(dm.systems))
          AND (
              p_query IS NULL
              OR dm.common_name ILIKE '%' || p_query || '%'
              OR coalesce(dm.scientific_name, '') ILIKE '%' || p_query || '%'
              OR EXISTS (
                  SELECT 1
                  FROM ehr.medicinal_plant_alias da
                  WHERE da.tenant_id = p_tenant_id
                    AND da.plant_monograph_id = dm.id
                    AND da.status = 'active'
                    AND da.alias_text ILIKE '%' || p_query || '%'
              )
              OR ehr.similarity(dm.common_name, p_query) > 0.25
              OR to_tsvector('english', coalesce(dm.search_text, ''))
                 @@ websearch_to_tsquery('english', p_query)
          )
    )
    SELECT
        c.id,
        c.slug,
        c.common_name,
        c.scientific_name,
        c.evidence_grade,
        c.systems,
        count(*) OVER () AS total_count
    FROM candidates c
    ORDER BY c.common_name
    LIMIT GREATEST(1, LEAST(coalesce(p_limit, 20), 100))
    OFFSET GREATEST(coalesce(p_offset, 0), 0)
$$;

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'medicinal_plant_source',
        'medicinal_plant_monograph',
        'medicinal_plant_alias',
        'herb_drug_interaction_release',
        'herb_drug_interaction',
        'medicinal_plant_revision'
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

GRANT EXECUTE ON FUNCTION ehr.search_medicinal_plant_monographs(
    uuid, text, text, integer, integer
) TO ehr_app;

COMMIT;
