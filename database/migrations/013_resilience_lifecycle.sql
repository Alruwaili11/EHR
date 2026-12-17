BEGIN;

CREATE TABLE ehr.downtime_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid,
    outage_type text NOT NULL CHECK (
        outage_type IN ('planned', 'unplanned', 'regional',
                        'interface', 'isolated-recovery')
    ),
    mode text NOT NULL CHECK (
        mode IN ('read-only', 'offline-documentation',
                 'isolated-recovery', 'paper', 'closed')
    ),
    declared_by uuid,
    reason text,
    started_at timestamptz NOT NULL DEFAULT now(),
    ended_at timestamptz,
    read_only_at timestamptz,
    recovery_target_at timestamptz,
    go_live_owner_id uuid,
    status text NOT NULL CHECK (
        status IN ('active', 'recovering', 'reconciliation',
                   'closed', 'post-review')
    ),
    bcp_document_id uuid,
    drill boolean NOT NULL DEFAULT false,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id)
        REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, declared_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, go_live_owner_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, bcp_document_id)
        REFERENCES ehr.document(tenant_id, id),
    CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE ehr.downtime_form (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    downtime_event_id uuid NOT NULL,
    patient_id uuid,
    encounter_id uuid,
    form_type text NOT NULL,
    form_version text NOT NULL,
    form_payload jsonb NOT NULL DEFAULT '{}',
    source_object_uri text,
    source_sha256 bytea,
    two_identifier_verified boolean NOT NULL DEFAULT false,
    recorded_by uuid,
    recorded_at timestamptz NOT NULL DEFAULT now(),
    reconciliation_status text NOT NULL CHECK (
        reconciliation_status IN ('unreconciled', 'matching',
                                   'conflict', 'reconciled',
                                   'entered-in-error')
    ),
    reconciled_by uuid,
    reconciled_at timestamptz,
    target_resource_type text,
    target_resource_id uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, downtime_event_id)
        REFERENCES ehr.downtime_event(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, recorded_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        reconciliation_status NOT IN ('reconciled', 'conflict')
        OR (reconciled_by IS NOT NULL AND reconciled_at IS NOT NULL)
    )
);

CREATE TABLE ehr.offline_document (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    facility_id uuid,
    device_id_hash bytea,
    local_record_id text NOT NULL,
    content_sha256 bytea NOT NULL,
    content_ciphertext bytea,
    content_object_uri text,
    created_locally_at timestamptz NOT NULL,
    author_principal_id uuid,
    sync_status text NOT NULL CHECK (
        sync_status IN ('pending', 'syncing', 'synced',
                        'conflict', 'rejected', 'entered-in-error')
    ),
    synced_at timestamptz,
    conflict_resolution jsonb,
    reconciliation_status text NOT NULL CHECK (
        reconciliation_status IN ('not-authoritative', 'pending',
                                   'merged', 'rejected', 'authoritative')
    ),
    target_resource_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, local_record_id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, author_principal_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.mobile_device (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    principal_id uuid,
    device_id_hash bytea NOT NULL,
    device_class text NOT NULL CHECK (
        device_class IN ('managed', 'byod', 'shared', 'kiosk')
    ),
    enrollment_status text NOT NULL CHECK (
        enrollment_status IN ('pending', 'enrolled', 'blocked',
                              'retired', 'wiped')
    ),
    containerized boolean NOT NULL DEFAULT false,
    remote_wipe_at timestamptz,
    remote_wipe_by uuid,
    last_attestation_at timestamptz,
    os_version text,
    patch_status text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, device_id_hash),
    FOREIGN KEY (tenant_id, principal_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, remote_wipe_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.backup_restore_test (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    test_name text NOT NULL,
    environment text NOT NULL,
    backup_snapshot_id text,
    started_at timestamptz NOT NULL,
    completed_at timestamptz,
    rto_objective interval,
    rpo_objective interval,
    measured_rto interval,
    measured_rpo interval,
    result text NOT NULL CHECK (
        result IN ('planned', 'in-progress', 'passed',
                   'failed', 'cancelled')
    ),
    restore_notes text,
    evidence_document_id uuid,
    performed_by uuid,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, evidence_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, performed_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.retention_policy (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    jurisdiction text,
    record_type text NOT NULL,
    retention_period interval,
    archive_after interval,
    legal_hold_override boolean NOT NULL DEFAULT true,
    purge_allowed boolean NOT NULL DEFAULT false,
    status text NOT NULL CHECK (
        status IN ('draft', 'approved', 'active', 'retired')
    ),
    effective_from timestamptz,
    effective_to timestamptz,
    approved_by uuid,
    approved_at timestamptz,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, jurisdiction, record_type, effective_from),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        effective_to IS NULL
        OR effective_from IS NULL
        OR effective_to >= effective_from
    )
);

CREATE TABLE ehr.retention_assignment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    resource_type text NOT NULL,
    resource_id uuid NOT NULL,
    patient_id uuid,
    policy_id uuid NOT NULL,
    assigned_at timestamptz NOT NULL DEFAULT now(),
    archive_at timestamptz,
    purge_eligible_at timestamptz,
    hold_status text NOT NULL CHECK (
        hold_status IN ('none', 'pending', 'active', 'released')
    ),
    status text NOT NULL CHECK (
        status IN ('active', 'archived', 'purged', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, policy_id)
        REFERENCES ehr.retention_policy(tenant_id, id)
);

CREATE TABLE ehr.legal_hold (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    hold_name text NOT NULL,
    hold_basis text NOT NULL,
    jurisdiction text,
    scope jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'released', 'cancelled')
    ),
    created_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    released_by uuid,
    released_at timestamptz,
    release_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, created_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, released_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'released'
        OR (released_by IS NOT NULL AND released_at IS NOT NULL)
    )
);

CREATE TABLE ehr.legal_hold_resource (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    hold_id uuid NOT NULL,
    resource_type text NOT NULL,
    resource_id uuid NOT NULL,
    patient_id uuid,
    status text NOT NULL CHECK (
        status IN ('active', 'released', 'entered-in-error')
    ),
    added_by uuid,
    added_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, hold_id, resource_type, resource_id),
    FOREIGN KEY (tenant_id, hold_id) REFERENCES ehr.legal_hold(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, added_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.purge_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    resource_type text NOT NULL,
    resource_id uuid,
    patient_id uuid,
    policy_id uuid,
    requested_by uuid NOT NULL,
    reason text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('pending', 'hold-check', 'approved',
                   'executing', 'completed', 'denied', 'failed')
    ),
    approved_by uuid,
    approved_at timestamptz,
    executed_at timestamptz,
    purge_artifact_sha256 bytea,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, policy_id)
        REFERENCES ehr.retention_policy(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status NOT IN ('approved', 'executing', 'completed')
        OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)
    )
);

CREATE TABLE ehr.archive_record (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    resource_type text NOT NULL,
    resource_id uuid NOT NULL,
    patient_id uuid,
    object_storage_uri text NOT NULL,
    object_sha256 bytea NOT NULL,
    archived_at timestamptz NOT NULL DEFAULT now(),
    retention_assignment_id uuid,
    status text NOT NULL CHECK (
        status IN ('archived', 'verified', 'retrievable',
                   'restoring', 'restored', 'destroyed')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, retention_assignment_id)
        REFERENCES ehr.retention_assignment(tenant_id, id)
);

CREATE TABLE ehr.data_quality_issue (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid,
    resource_type text,
    resource_id uuid,
    issue_category text NOT NULL,
    severity text NOT NULL CHECK (
        severity IN ('info', 'warning', 'error', 'critical')
    ),
    detected_at timestamptz NOT NULL DEFAULT now(),
    resolved_at timestamptz,
    resolved_by uuid,
    resolution text,
    status text NOT NULL CHECK (
        status IN ('open', 'in-review', 'resolved', 'accepted-risk')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, resolved_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.vendor_exit_export (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    export_format text NOT NULL,
    scope jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('requested', 'validated', 'generating',
                   'ready', 'failed', 'expired')
    ),
    object_storage_uri text,
    manifest_sha256 bytea,
    validation_result jsonb NOT NULL DEFAULT '{}',
    requested_by uuid,
    requested_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    expires_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.reidentification_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    dataset_id uuid NOT NULL,
    patient_id uuid,
    purpose text NOT NULL,
    legal_basis text,
    requested_by uuid,
    approved_by uuid,
    status text NOT NULL CHECK (
        status IN ('requested', 'privacy-review', 'approved',
                   'denied', 'completed', 'revoked')
    ),
    requested_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    artifact_reference text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, dataset_id)
        REFERENCES ehr.deidentified_dataset(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE INDEX downtime_facility_status_idx
    ON ehr.downtime_event(tenant_id, facility_id, status, started_at);
CREATE INDEX downtime_form_reconciliation_idx
    ON ehr.downtime_form(
        tenant_id, downtime_event_id, reconciliation_status
    );
CREATE INDEX offline_document_sync_idx
    ON ehr.offline_document(tenant_id, sync_status, reconciliation_status);
CREATE INDEX mobile_device_status_idx
    ON ehr.mobile_device(tenant_id, enrollment_status);
CREATE INDEX backup_restore_result_idx
    ON ehr.backup_restore_test(tenant_id, result, started_at);
CREATE INDEX retention_assignment_purge_idx
    ON ehr.retention_assignment(tenant_id, hold_status, purge_eligible_at);
CREATE INDEX legal_hold_status_idx
    ON ehr.legal_hold(tenant_id, status);
CREATE INDEX purge_status_idx
    ON ehr.purge_request(tenant_id, status, executed_at);
CREATE INDEX archive_status_idx
    ON ehr.archive_record(tenant_id, status, archived_at);
CREATE INDEX data_quality_status_idx
    ON ehr.data_quality_issue(tenant_id, status, severity);
CREATE INDEX vendor_exit_status_idx
    ON ehr.vendor_exit_export(tenant_id, status, requested_at);

CREATE OR REPLACE FUNCTION ehr.prevent_resilience_lifecycle_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'closed downtime, hold, purge or export evidence is immutable';
END
$$;

CREATE TRIGGER downtime_closed_append_only
BEFORE UPDATE OR DELETE ON ehr.downtime_event
FOR EACH ROW
WHEN (OLD.status IN ('closed', 'post-review'))
EXECUTE FUNCTION ehr.prevent_resilience_lifecycle_mutation();

CREATE TRIGGER offline_authoritative_append_only
BEFORE UPDATE OR DELETE ON ehr.offline_document
FOR EACH ROW
WHEN (OLD.reconciliation_status = 'authoritative')
EXECUTE FUNCTION ehr.prevent_resilience_lifecycle_mutation();

CREATE TRIGGER purge_completed_append_only
BEFORE UPDATE OR DELETE ON ehr.purge_request
FOR EACH ROW
WHEN (OLD.status IN ('completed', 'failed'))
EXECUTE FUNCTION ehr.prevent_resilience_lifecycle_mutation();

CREATE TRIGGER archive_destroyed_append_only
BEFORE UPDATE OR DELETE ON ehr.archive_record
FOR EACH ROW
WHEN (OLD.status = 'destroyed')
EXECUTE FUNCTION ehr.prevent_resilience_lifecycle_mutation();

CREATE OR REPLACE FUNCTION ehr.prevent_purge_with_legal_hold()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status IN ('approved', 'executing', 'completed')
       AND EXISTS (
           SELECT 1
           FROM ehr.legal_hold_resource lhr
           WHERE lhr.tenant_id = NEW.tenant_id
             AND lhr.status = 'active'
             AND lhr.patient_id = NEW.patient_id
       )
    THEN
        RAISE EXCEPTION 'active legal hold blocks purge approval';
    END IF;
    RETURN NEW;
END
$$;

CREATE TRIGGER purge_active_hold_guard
BEFORE INSERT OR UPDATE ON ehr.purge_request
FOR EACH ROW EXECUTE FUNCTION ehr.prevent_purge_with_legal_hold();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'downtime_event',
        'downtime_form',
        'offline_document',
        'mobile_device',
        'backup_restore_test',
        'retention_policy',
        'retention_assignment',
        'legal_hold',
        'legal_hold_resource',
        'purge_request',
        'archive_record',
        'data_quality_issue',
        'vendor_exit_export',
        'reidentification_request'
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

COMMIT;
