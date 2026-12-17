BEGIN;

CREATE TABLE ehr.provider_schedule (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    location_id uuid,
    timezone text NOT NULL,
    valid_from date NOT NULL,
    valid_to date,
    recurrence jsonb NOT NULL DEFAULT '{}',
    slot_minutes integer NOT NULL CHECK (slot_minutes > 0),
    capacity integer NOT NULL DEFAULT 1 CHECK (capacity > 0),
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'retired')),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

CREATE TABLE ehr.schedule_resource (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    location_id uuid,
    resource_type text NOT NULL,
    name text NOT NULL,
    status text NOT NULL CHECK (status IN ('active', 'inactive', 'maintenance')),
    capacity integer NOT NULL DEFAULT 1 CHECK (capacity > 0),
    metadata jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id)
);

ALTER TABLE ehr.appointment
    ADD COLUMN IF NOT EXISTS recurring_series_id uuid,
    ADD COLUMN IF NOT EXISTS waitlist_rank integer,
    ADD COLUMN IF NOT EXISTS overbooking_authorized_by uuid,
    ADD COLUMN IF NOT EXISTS overbooking_reason text,
    ADD COLUMN IF NOT EXISTS checked_in_at timestamptz,
    ADD COLUMN IF NOT EXISTS identity_verified_at timestamptz,
    ADD COLUMN IF NOT EXISTS reminder_status text,
    ADD COLUMN IF NOT EXISTS no_show_at timestamptz;

ALTER TABLE ehr.appointment
    ADD CONSTRAINT appointment_overbooking_authority
    FOREIGN KEY (tenant_id, overbooking_authorized_by)
    REFERENCES ehr.principal(tenant_id, id);

CREATE TABLE ehr.appointment_waitlist (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    provider_id uuid,
    appointment_type text,
    desired_from timestamptz,
    desired_to timestamptz,
    rank integer CHECK (rank > 0),
    status text NOT NULL CHECK (
        status IN ('active', 'offered', 'booked', 'cancelled', 'expired')
    ),
    requested_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, requested_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (desired_to IS NULL OR desired_from IS NULL OR desired_to >= desired_from)
);

CREATE TABLE ehr.appointment_reminder (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    appointment_id uuid NOT NULL,
    channel text NOT NULL CHECK (
        channel IN ('sms', 'email', 'voice', 'portal', 'postal')
    ),
    scheduled_at timestamptz NOT NULL,
    sent_at timestamptz,
    delivered_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('scheduled', 'sent', 'delivered', 'failed', 'cancelled')
    ),
    provider_response text,
    unique_key text,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, unique_key),
    FOREIGN KEY (tenant_id, appointment_id)
        REFERENCES ehr.appointment(tenant_id, id)
);

CREATE TABLE ehr.queue_entry (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    location_id uuid,
    patient_id uuid NOT NULL,
    appointment_id uuid,
    queue_type text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('waiting', 'called', 'in-service', 'on-hold',
                   'completed', 'cancelled', 'no-show')
    ),
    priority integer NOT NULL DEFAULT 100 CHECK (priority >= 0),
    arrived_at timestamptz NOT NULL DEFAULT now(),
    called_at timestamptz,
    started_at timestamptz,
    completed_at timestamptz,
    room_resource_id uuid,
    version integer NOT NULL DEFAULT 1,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, appointment_id)
        REFERENCES ehr.appointment(tenant_id, id),
    FOREIGN KEY (tenant_id, room_resource_id)
        REFERENCES ehr.schedule_resource(tenant_id, id)
);

CREATE TABLE ehr.kiosk_checkin (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    appointment_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    identity_method text,
    identity_verified_at timestamptz,
    verification_attempt_count integer NOT NULL DEFAULT 0,
    status text NOT NULL CHECK (
        status IN ('started', 'verified', 'failed', 'manual-review',
                   'completed', 'cancelled')
    ),
    consent_snapshot jsonb NOT NULL DEFAULT '{}',
    device_id_hash bytea,
    started_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, appointment_id)
        REFERENCES ehr.appointment(tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id)
);

CREATE TABLE ehr.order_reconciliation (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    reconciliation_type text NOT NULL CHECK (
        reconciliation_type IN ('admission', 'transfer', 'discharge',
                                'ambulatory', 'referral')
    ),
    status text NOT NULL CHECK (
        status IN ('pending', 'in-progress', 'completed', 'cancelled')
    ),
    reconciled_by uuid,
    reconciled_at timestamptz,
    findings jsonb NOT NULL DEFAULT '[]',
    source_encounters jsonb NOT NULL DEFAULT '[]',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.specimen (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    service_request_id uuid,
    specimen_type text NOT NULL,
    accession_number text,
    container_id text,
    collected_at timestamptz,
    collected_by uuid,
    received_at timestamptz,
    received_by uuid,
    status text NOT NULL CHECK (
        status IN ('planned', 'collected', 'received', 'rejected',
                   'stored', 'discarded', 'entered-in-error')
    ),
    chain_of_custody jsonb NOT NULL DEFAULT '[]',
    source_details jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, accession_number),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, service_request_id)
        REFERENCES ehr.service_request(tenant_id, id),
    FOREIGN KEY (tenant_id, collected_by) REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, received_by) REFERENCES ehr.principal(tenant_id, id)
);

ALTER TABLE ehr.observation
    ADD COLUMN IF NOT EXISTS criticality text,
    ADD COLUMN IF NOT EXISTS critical_result_status text,
    ADD COLUMN IF NOT EXISTS result_reconciled_at timestamptz,
    ADD COLUMN IF NOT EXISTS result_reconciled_by uuid;

ALTER TABLE ehr.observation
    ADD CONSTRAINT observation_result_reconciler_fk
    FOREIGN KEY (tenant_id, result_reconciled_by)
    REFERENCES ehr.principal(tenant_id, id);

CREATE TABLE ehr.critical_result_notification (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    observation_id uuid,
    service_request_id uuid,
    severity text NOT NULL CHECK (severity IN ('critical', 'panic')),
    notified_at timestamptz NOT NULL DEFAULT now(),
    notified_role text NOT NULL,
    recipient_id uuid,
    notification_channel text NOT NULL,
    readback_required boolean NOT NULL DEFAULT true,
    readback_text text,
    acknowledged_at timestamptz,
    acknowledged_by uuid,
    escalated_at timestamptz,
    escalation_count integer NOT NULL DEFAULT 0,
    closed_at timestamptz,
    closed_by uuid,
    closure_reason text,
    status text NOT NULL CHECK (
        status IN ('notified', 'acknowledged', 'escalated', 'closed',
                   'failed', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, observation_id)
        REFERENCES ehr.observation(tenant_id, id),
    FOREIGN KEY (tenant_id, service_request_id)
        REFERENCES ehr.service_request(tenant_id, id),
    FOREIGN KEY (tenant_id, recipient_id)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, acknowledged_by)
        REFERENCES ehr.principal(tenant_id, id),
    FOREIGN KEY (tenant_id, closed_by)
        REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status NOT IN ('acknowledged', 'closed')
        OR (acknowledged_at IS NOT NULL AND acknowledged_by IS NOT NULL)
    ),
    CHECK (
        status <> 'closed'
        OR (closed_at IS NOT NULL AND closed_by IS NOT NULL
            AND closure_reason IS NOT NULL)
    )
);

CREATE TABLE ehr.referral_loop (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    referring_provider_id uuid,
    specialist_provider_id uuid,
    service_request_id uuid,
    specialty text,
    reason text,
    status text NOT NULL CHECK (
        status IN ('draft', 'sent', 'accepted', 'scheduled', 'seen',
                   'report-received', 'closed', 'declined', 'cancelled')
    ),
    sent_at timestamptz,
    accepted_at timestamptz,
    seen_at timestamptz,
    report_received_at timestamptz,
    closed_at timestamptz,
    closed_by uuid,
    closure_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, referring_provider_id)
        REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, specialist_provider_id)
        REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, service_request_id)
        REFERENCES ehr.service_request(tenant_id, id),
    FOREIGN KEY (tenant_id, closed_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        status <> 'closed'
        OR (closed_at IS NOT NULL AND closed_by IS NOT NULL)
    )
);

CREATE TABLE ehr.interface_event (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid,
    facility_id uuid,
    interface_name text NOT NULL,
    direction text NOT NULL CHECK (direction IN ('inbound', 'outbound')),
    message_type text,
    external_id text,
    payload_hash bytea,
    status text NOT NULL CHECK (
        status IN ('received', 'validated', 'reconciled', 'failed',
                   'queued', 'sent', 'replayed', 'entered-in-error')
    ),
    error_code text,
    error_message_safe text,
    correlation_id uuid NOT NULL,
    idempotency_key uuid,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    replay_of_id uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, replay_of_id)
        REFERENCES ehr.interface_event(tenant_id, id)
);

CREATE INDEX provider_schedule_provider_idx
    ON ehr.provider_schedule(tenant_id, provider_id, valid_from);
CREATE INDEX appointment_scheduling_patient_time_idx
    ON ehr.appointment(tenant_id, patient_id, starts_at);
CREATE INDEX waitlist_rank_idx
    ON ehr.appointment_waitlist(tenant_id, status, desired_from, rank);
CREATE INDEX queue_facility_status_idx
    ON ehr.queue_entry(tenant_id, facility_id, status, arrived_at);
CREATE INDEX kiosk_appointment_idx
    ON ehr.kiosk_checkin(tenant_id, appointment_id, status);
CREATE INDEX specimen_accession_idx
    ON ehr.specimen(tenant_id, accession_number);
CREATE INDEX critical_result_status_idx
    ON ehr.critical_result_notification(
        tenant_id, patient_id, status, notified_at
    );
CREATE INDEX referral_loop_status_idx
    ON ehr.referral_loop(tenant_id, patient_id, status);
CREATE INDEX interface_event_status_idx
    ON ehr.interface_event(tenant_id, interface_name, status, occurred_at);

CREATE OR REPLACE FUNCTION ehr.prevent_order_result_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'critical-result and referral closure history is append-only';
END
$$;

CREATE TRIGGER critical_result_append_only
BEFORE UPDATE OR DELETE ON ehr.critical_result_notification
FOR EACH ROW
WHEN (OLD.status IN ('closed', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_order_result_mutation();

CREATE TRIGGER referral_loop_append_only
BEFORE UPDATE OR DELETE ON ehr.referral_loop
FOR EACH ROW
WHEN (OLD.status IN ('closed', 'cancelled'))
EXECUTE FUNCTION ehr.prevent_order_result_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'provider_schedule',
        'schedule_resource',
        'appointment_waitlist',
        'appointment_reminder',
        'queue_entry',
        'kiosk_checkin',
        'order_reconciliation',
        'specimen',
        'critical_result_notification',
        'referral_loop',
        'interface_event'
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
