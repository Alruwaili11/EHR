BEGIN;

CREATE TABLE ehr.drug_monograph_source (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    source_name text NOT NULL,
    source_type text NOT NULL CHECK (
        source_type IN ('licensed-database', 'open-government',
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

CREATE TABLE ehr.drug_monograph (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    slug text NOT NULL,
    generic_name text NOT NULL,
    brand_names text[] NOT NULL DEFAULT '{}',
    aliases text[] NOT NULL DEFAULT '{}',
    rxnorm_cui text,
    rxnorm_release text,
    ndc_codes text[] NOT NULL DEFAULT '{}',
    snomed_concept_id text,
    dea_schedule text,
    therapeutic_class text,
    pharmacologic_class text,
    body_system text,
    routes text[] NOT NULL DEFAULT '{}',
    is_active boolean NOT NULL DEFAULT true,
    is_high_alert boolean NOT NULL DEFAULT false,
    has_black_box_warning boolean NOT NULL DEFAULT false,
    requires_rems boolean NOT NULL DEFAULT false,
    black_box_text text,
    contraindications jsonb NOT NULL DEFAULT '[]',
    adverse_effects jsonb NOT NULL DEFAULT '[]',
    drug_interactions jsonb NOT NULL DEFAULT '[]',
    dosing jsonb NOT NULL DEFAULT '[]',
    nursing_assessment jsonb NOT NULL DEFAULT '[]',
    administration jsonb NOT NULL DEFAULT '[]',
    patient_education jsonb NOT NULL DEFAULT '[]',
    source_id uuid,
    source_files text[] NOT NULL DEFAULT '{}',
    search_text text,
    locked_fields text[] NOT NULL DEFAULT '{}',
    source_kind text NOT NULL CHECK (
        source_kind IN ('import', 'admin', 'licensed', 'migration')
    ),
    version integer NOT NULL DEFAULT 1,
    created_by uuid,
    updated_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, slug),
    FOREIGN KEY (tenant_id, source_id)
        REFERENCES ehr.drug_monograph_source(tenant_id, id),
    FOREIGN KEY (tenant_id, created_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, updated_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.drug_monograph_revision (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    drug_monograph_id uuid NOT NULL,
    revision_number integer NOT NULL CHECK (revision_number > 0),
    action text NOT NULL CHECK (
        action IN ('create', 'update', 'import', 'deactivate',
                   'restore', 'entered-in-error')
    ),
    before_data jsonb,
    after_data jsonb NOT NULL,
    changed_fields text[] NOT NULL DEFAULT '{}',
    note text,
    actor_principal_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, drug_monograph_id, revision_number),
    FOREIGN KEY (tenant_id, drug_monograph_id)
        REFERENCES ehr.drug_monograph(tenant_id, id),
    FOREIGN KEY (tenant_id, actor_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.drug_import_run (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    source_id uuid NOT NULL,
    import_version text NOT NULL,
    mode text NOT NULL CHECK (
        mode IN ('dry-run', 'incremental', 'force', 'reconciliation')
    ),
    status text NOT NULL CHECK (
        status IN ('started', 'completed', 'failed', 'cancelled')
    ),
    source_hash bytea,
    received_count integer,
    created_count integer,
    updated_count integer,
    deactivated_count integer,
    conflict_count integer,
    started_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    started_by uuid,
    result_summary jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, source_id)
        REFERENCES ehr.drug_monograph_source(tenant_id, id),
    FOREIGN KEY (tenant_id, started_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'completed'
        OR (completed_at IS NOT NULL
            AND source_hash IS NOT NULL)
    )
);

CREATE TABLE ehr.drug_monograph_import_item (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    import_run_id uuid NOT NULL,
    drug_monograph_id uuid,
    source_slug text NOT NULL,
    source_hash bytea NOT NULL,
    disposition text NOT NULL CHECK (
        disposition IN ('created', 'updated', 'unchanged',
                        'deactivated', 'conflict', 'rejected')
    ),
    conflict_reason text,
    original_values jsonb,
    normalized_values jsonb,
    processed_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, import_run_id)
        REFERENCES ehr.drug_import_run(tenant_id, id),
    FOREIGN KEY (tenant_id, drug_monograph_id)
        REFERENCES ehr.drug_monograph(tenant_id, id)
);

CREATE TABLE ehr.drug_alias (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    drug_monograph_id uuid NOT NULL,
    alias_type text NOT NULL CHECK (
        alias_type IN ('generic', 'brand', 'abbreviation',
                       'search-term', 'historical')
    ),
    alias_text text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('active', 'inactive', 'retired')
    ),
    source_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, drug_monograph_id, alias_type, alias_text),
    FOREIGN KEY (tenant_id, drug_monograph_id)
        REFERENCES ehr.drug_monograph(tenant_id, id),
    FOREIGN KEY (tenant_id, source_id)
        REFERENCES ehr.drug_monograph_source(tenant_id, id)
);

CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX drug_monograph_name_trgm_idx
    ON ehr.drug_monograph USING GIN (generic_name gin_trgm_ops);
CREATE INDEX drug_monograph_alias_trgm_idx
    ON ehr.drug_alias USING GIN (alias_text gin_trgm_ops);
CREATE INDEX drug_monograph_search_idx
    ON ehr.drug_monograph USING GIN (
        to_tsvector('english', coalesce(search_text, ''))
    );
CREATE INDEX drug_monograph_active_class_idx
    ON ehr.drug_monograph(
        tenant_id, is_active, therapeutic_class
    );
CREATE INDEX drug_monograph_safety_idx
    ON ehr.drug_monograph(
        tenant_id, is_high_alert, has_black_box_warning, requires_rems
    );
CREATE INDEX drug_revision_monograph_idx
    ON ehr.drug_monograph_revision(
        tenant_id, drug_monograph_id, revision_number DESC
    );

CREATE OR REPLACE FUNCTION ehr.prevent_drug_catalog_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'drug reference revisions and import evidence are immutable';
END
$$;

CREATE TRIGGER drug_monograph_revision_append_only
BEFORE UPDATE OR DELETE ON ehr.drug_monograph_revision
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_drug_catalog_mutation();

CREATE TRIGGER drug_import_item_append_only
BEFORE UPDATE OR DELETE ON ehr.drug_monograph_import_item
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_drug_catalog_mutation();

CREATE OR REPLACE FUNCTION ehr.search_drug_monographs(
    p_tenant_id uuid,
    p_query text DEFAULT NULL,
    p_class text DEFAULT NULL,
    p_route text DEFAULT NULL,
    p_safety text DEFAULT NULL,
    p_limit integer DEFAULT 20,
    p_offset integer DEFAULT 0
)
RETURNS TABLE (
    id uuid,
    slug text,
    generic_name text,
    brand_names text[],
    therapeutic_class text,
    routes text[],
    is_high_alert boolean,
    has_black_box_warning boolean,
    requires_rems boolean,
    total_count bigint
)
LANGUAGE sql
STABLE
AS $$
    WITH candidates AS (
        SELECT
            dm.*,
            ehr.similarity(dm.generic_name, coalesce(p_query, '')) AS name_similarity,
            to_tsvector('english', coalesce(dm.search_text, ''))
                @@ websearch_to_tsquery('english', coalesce(p_query, ''))
                AS full_text_match
        FROM ehr.drug_monograph dm
        WHERE dm.tenant_id = p_tenant_id
          AND dm.is_active = true
          AND (p_class IS NULL OR dm.therapeutic_class = p_class)
          AND (p_route IS NULL OR p_route = ANY(dm.routes))
          AND (
              p_safety IS NULL
              OR (p_safety = 'high-alert' AND dm.is_high_alert)
              OR (p_safety = 'black-box' AND dm.has_black_box_warning)
              OR (p_safety = 'rems' AND dm.requires_rems)
          )
          AND (
              p_query IS NULL
              OR dm.generic_name ILIKE '%' || p_query || '%'
              OR EXISTS (
                  SELECT 1
                  FROM unnest(dm.brand_names) AS brand
                  WHERE brand ILIKE '%' || p_query || '%'
              )
              OR EXISTS (
                  SELECT 1
                  FROM ehr.drug_alias da
                  WHERE da.tenant_id = p_tenant_id
                    AND da.drug_monograph_id = dm.id
                    AND da.status = 'active'
                    AND da.alias_text ILIKE '%' || p_query || '%'
              )
              OR ehr.similarity(dm.generic_name, p_query) > 0.25
              OR to_tsvector('english', coalesce(dm.search_text, ''))
                 @@ websearch_to_tsquery('english', p_query)
          )
    )
    SELECT
        c.id,
        c.slug,
        c.generic_name,
        c.brand_names,
        c.therapeutic_class,
        c.routes,
        c.is_high_alert,
        c.has_black_box_warning,
        c.requires_rems,
        count(*) OVER () AS total_count
    FROM candidates c
    ORDER BY
        CASE
            WHEN p_query IS NULL THEN 0
            WHEN c.generic_name ILIKE '%' || p_query || '%' THEN 3
            WHEN c.name_similarity > 0.25 THEN 2
            WHEN c.full_text_match THEN 1
            ELSE 0
        END DESC,
        c.generic_name
    LIMIT GREATEST(1, LEAST(coalesce(p_limit, 20), 100))
    OFFSET GREATEST(coalesce(p_offset, 0), 0)
$$;

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'drug_monograph_source',
        'drug_monograph',
        'drug_monograph_revision',
        'drug_import_run',
        'drug_monograph_import_item',
        'drug_alias'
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

GRANT EXECUTE ON FUNCTION ehr.search_drug_monographs(
    uuid, text, text, text, text, integer, integer
) TO ehr_app;

COMMIT;
