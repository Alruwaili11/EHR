BEGIN;

CREATE TABLE ehr.transition_episode (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    transition_type text NOT NULL CHECK (
        transition_type IN ('admission', 'transfer', 'discharge',
                            'observation', 'readmission')
    ),
    from_location_id uuid,
    to_location_id uuid,
    occurred_at timestamptz NOT NULL,
    status text NOT NULL CHECK (
        status IN ('planned', 'in-progress', 'completed',
                   'cancelled', 'entered-in-error')
    ),
    handoff_id uuid,
    medication_reconciliation_id uuid,
    order_reconciliation_id uuid,
    discharge_summary_document_id uuid,
    actor_id uuid,
    metadata jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, from_location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, to_location_id) REFERENCES ehr.location(tenant_id, id),
    FOREIGN KEY (tenant_id, handoff_id) REFERENCES ehr.nursing_handoff(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_reconciliation_id)
        REFERENCES ehr.medication_reconciliation(tenant_id, id),
    FOREIGN KEY (tenant_id, order_reconciliation_id)
        REFERENCES ehr.order_reconciliation(tenant_id, id),
    FOREIGN KEY (tenant_id, discharge_summary_document_id)
        REFERENCES ehr.document(tenant_id, id),
    FOREIGN KEY (tenant_id, actor_id) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.discharge_medication_list (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    transition_episode_id uuid,
    medication_order_id uuid,
    medication_statement_id uuid,
    disposition text NOT NULL CHECK (
        disposition IN ('continue', 'start', 'stop', 'change',
                        'hold', 'not-prescribed')
    ),
    instructions text,
    reconciled_by uuid,
    reconciled_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'pending-review', 'final',
                   'amended', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, transition_episode_id)
        REFERENCES ehr.transition_episode(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_order_id)
        REFERENCES ehr.medication_order(tenant_id, id),
    FOREIGN KEY (tenant_id, medication_statement_id)
        REFERENCES ehr.medication_statement(tenant_id, id),
    FOREIGN KEY (tenant_id, reconciled_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (
        medication_order_id IS NOT NULL
        OR medication_statement_id IS NOT NULL
    )
);

CREATE TABLE ehr.care_management_registry (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    registry_type text NOT NULL,
    risk_tier text,
    attributed_payer text,
    care_manager_id uuid,
    enrolled_at timestamptz,
    discharged_at timestamptz,
    gaps jsonb NOT NULL DEFAULT '[]',
    goals jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('draft', 'active', 'on-hold', 'discharged',
                   'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, care_manager_id)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.sdoh_assessment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    instrument_code text NOT NULL,
    instrument_version text NOT NULL,
    responses jsonb NOT NULL DEFAULT '{}',
    needs jsonb NOT NULL DEFAULT '[]',
    assessed_by uuid,
    assessed_at timestamptz NOT NULL DEFAULT now(),
    referral_status jsonb NOT NULL DEFAULT '{}',
    status text NOT NULL CHECK (
        status IN ('draft', 'final', 'amended', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, assessed_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.interpreter_request (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    language_code text NOT NULL,
    modality text NOT NULL CHECK (
        modality IN ('in-person', 'video', 'phone', 'qualified-bilingual')
    ),
    requested_at timestamptz NOT NULL DEFAULT now(),
    provided_by text,
    provided_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('requested', 'assigned', 'provided', 'declined',
                   'cancelled', 'entered-in-error')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id)
);

CREATE TABLE ehr.remote_patient_data (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    source_device text,
    data_type text NOT NULL,
    observed_at timestamptz NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now(),
    payload jsonb NOT NULL DEFAULT '{}',
    payload_sha256 bytea,
    status text NOT NULL CHECK (
        status IN ('received', 'reviewed', 'alerted', 'entered-in-error')
    ),
    reviewed_by uuid,
    reviewed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, reviewed_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.post_discharge_outreach (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    transition_episode_id uuid,
    outreach_type text NOT NULL,
    scheduled_at timestamptz,
    attempted_at timestamptz,
    completed_at timestamptz,
    outcome text,
    assigned_to uuid,
    status text NOT NULL CHECK (
        status IN ('planned', 'attempted', 'completed',
                   'failed', 'cancelled')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, transition_episode_id)
        REFERENCES ehr.transition_episode(tenant_id, id),
    FOREIGN KEY (tenant_id, assigned_to) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.eligibility_check (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    coverage_id uuid,
    payer_code text NOT NULL,
    requested_at timestamptz NOT NULL DEFAULT now(),
    request_x12_control_number text,
    response_x12_control_number text,
    status text NOT NULL CHECK (
        status IN ('requested', 'active', 'inactive', 'error',
                   'partial', 'cancelled')
    ),
    response_payload jsonb,
    response_sha256 bytea,
    expires_at timestamptz,
    correlation_id uuid NOT NULL,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, coverage_id) REFERENCES ehr.coverage(tenant_id, id)
);

CREATE TABLE ehr.prior_authorization (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    coverage_id uuid,
    service_request_id uuid,
    payer_code text NOT NULL,
    authorization_number text,
    requested_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'submitted', 'pending', 'approved',
                   'denied', 'partial', 'cancelled', 'expired')
    ),
    decision_code text,
    decision_reason text,
    appeal_status text,
    submitted_by uuid,
    reviewed_at timestamptz,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, coverage_id) REFERENCES ehr.coverage(tenant_id, id),
    FOREIGN KEY (tenant_id, service_request_id)
        REFERENCES ehr.service_request(tenant_id, id),
    FOREIGN KEY (tenant_id, submitted_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.charge (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    encounter_id uuid,
    service_request_id uuid,
    procedure_code text NOT NULL,
    modifier_codes text[] NOT NULL DEFAULT '{}',
    diagnosis_codes text[] NOT NULL DEFAULT '{}',
    units numeric NOT NULL CHECK (units > 0),
    charge_amount numeric NOT NULL CHECK (charge_amount >= 0),
    currency_code char(3) NOT NULL DEFAULT 'USD',
    facility_id uuid,
    provider_id uuid,
    place_of_service text,
    status text NOT NULL CHECK (
        status IN ('draft', 'captured', 'held', 'scrubbed',
                   'billed', 'voided', 'entered-in-error')
    ),
    coding_assistance jsonb NOT NULL DEFAULT '{}',
    audited_at timestamptz,
    audited_by uuid,
    idempotency_key uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id),
    FOREIGN KEY (tenant_id, service_request_id)
        REFERENCES ehr.service_request(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id),
    FOREIGN KEY (tenant_id, provider_id) REFERENCES ehr.provider(tenant_id, id),
    FOREIGN KEY (tenant_id, audited_by) REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.claim (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    coverage_id uuid,
    facility_id uuid,
    claim_type text NOT NULL CHECK (
        claim_type IN ('cms-1500', '837p', '837i', '837d')
    ),
    claim_control_number text NOT NULL,
    status text NOT NULL CHECK (
        status IN ('draft', 'scrubbed', 'submitted', 'accepted',
                   'rejected', 'paid', 'partially-paid', 'denied',
                   'voided')
    ),
    submitted_at timestamptz,
    submitted_external_id text,
    total_charge numeric NOT NULL CHECK (total_charge >= 0),
    allowed_amount numeric,
    paid_amount numeric,
    patient_responsibility numeric,
    claim_payload_sha256 bytea,
    scrub_results jsonb NOT NULL DEFAULT '[]',
    denial_reason text,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, claim_control_number),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, coverage_id) REFERENCES ehr.coverage(tenant_id, id),
    FOREIGN KEY (tenant_id, facility_id) REFERENCES ehr.facility(tenant_id, id)
);

CREATE TABLE ehr.claim_line (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    claim_id uuid NOT NULL,
    charge_id uuid,
    line_number integer NOT NULL CHECK (line_number > 0),
    procedure_code text NOT NULL,
    modifier_codes text[] NOT NULL DEFAULT '{}',
    diagnosis_codes text[] NOT NULL DEFAULT '{}',
    units numeric NOT NULL CHECK (units > 0),
    charge_amount numeric NOT NULL CHECK (charge_amount >= 0),
    allowed_amount numeric,
    paid_amount numeric,
    adjustment_codes jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, claim_id, line_number),
    FOREIGN KEY (tenant_id, claim_id) REFERENCES ehr.claim(tenant_id, id),
    FOREIGN KEY (tenant_id, charge_id) REFERENCES ehr.charge(tenant_id, id)
);

CREATE TABLE ehr.remittance (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    payer_code text NOT NULL,
    remittance_control_number text NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now(),
    total_paid numeric NOT NULL CHECK (total_paid >= 0),
    total_adjustment numeric NOT NULL CHECK (total_adjustment >= 0),
    x12_payload_sha256 bytea,
    status text NOT NULL CHECK (
        status IN ('received', 'reconciled', 'exception',
                   'entered-in-error')
    ),
    reconciled_at timestamptz,
    reconciled_by uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, remittance_control_number),
    FOREIGN KEY (tenant_id, reconciled_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.remittance_line (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    remittance_id uuid NOT NULL,
    claim_id uuid,
    claim_line_id uuid,
    line_number integer,
    allowed_amount numeric,
    paid_amount numeric,
    adjustment_amount numeric,
    adjustment_codes jsonb NOT NULL DEFAULT '[]',
    denial_reason text,
    status text NOT NULL CHECK (
        status IN ('matched', 'unmatched', 'exception', 'reconciled')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, remittance_id)
        REFERENCES ehr.remittance(tenant_id, id),
    FOREIGN KEY (tenant_id, claim_id) REFERENCES ehr.claim(tenant_id, id),
    FOREIGN KEY (tenant_id, claim_line_id)
        REFERENCES ehr.claim_line(tenant_id, id)
);

CREATE TABLE ehr.denial_appeal (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    claim_id uuid NOT NULL,
    claim_line_id uuid,
    denial_category text,
    appeal_level text,
    reason text NOT NULL,
    evidence_document_ids jsonb NOT NULL DEFAULT '[]',
    status text NOT NULL CHECK (
        status IN ('draft', 'submitted', 'pending', 'approved',
                   'denied', 'withdrawn')
    ),
    submitted_at timestamptz,
    submitted_by uuid,
    decision_at timestamptz,
    decision_reason text,
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, claim_id) REFERENCES ehr.claim(tenant_id, id),
    FOREIGN KEY (tenant_id, claim_line_id)
        REFERENCES ehr.claim_line(tenant_id, id),
    FOREIGN KEY (tenant_id, submitted_by)
        REFERENCES ehr.principal(tenant_id, id)
);

CREATE TABLE ehr.patient_estimate (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    coverage_id uuid,
    encounter_id uuid,
    estimate_basis jsonb NOT NULL DEFAULT '{}',
    gross_amount numeric NOT NULL CHECK (gross_amount >= 0),
    insurance_estimate numeric NOT NULL CHECK (insurance_estimate >= 0),
    patient_estimate numeric NOT NULL CHECK (patient_estimate >= 0),
    currency_code char(3) NOT NULL DEFAULT 'USD',
    good_faith_requirement text,
    generated_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    status text NOT NULL CHECK (
        status IN ('draft', 'presented', 'accepted', 'expired',
                   'superseded')
    ),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, coverage_id) REFERENCES ehr.coverage(tenant_id, id),
    FOREIGN KEY (tenant_id, encounter_id) REFERENCES ehr.encounter(tenant_id, id)
);

CREATE TABLE ehr.patient_balance (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    claim_id uuid,
    balance_type text NOT NULL,
    original_amount numeric NOT NULL CHECK (original_amount >= 0),
    current_amount numeric NOT NULL CHECK (current_amount >= 0),
    currency_code char(3) NOT NULL DEFAULT 'USD',
    status text NOT NULL CHECK (
        status IN ('open', 'partially-paid', 'paid', 'adjusted',
                   'written-off', 'in-collections')
    ),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, claim_id) REFERENCES ehr.claim(tenant_id, id)
);

CREATE TABLE ehr.patient_payment (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    balance_id uuid,
    payment_method text NOT NULL,
    amount numeric NOT NULL CHECK (amount > 0),
    currency_code char(3) NOT NULL DEFAULT 'USD',
    posted_at timestamptz,
    processor_reference text,
    receipt_document_id uuid,
    status text NOT NULL CHECK (
        status IN ('pending', 'posted', 'reversed', 'failed')
    ),
    reversed_at timestamptz,
    reversal_reason text,
    idempotency_key uuid,
    UNIQUE (tenant_id, id),
    UNIQUE (tenant_id, idempotency_key),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, balance_id) REFERENCES ehr.patient_balance(tenant_id, id),
    FOREIGN KEY (tenant_id, receipt_document_id)
        REFERENCES ehr.document(tenant_id, id)
);

CREATE TABLE ehr.payment_plan (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id uuid NOT NULL,
    patient_id uuid NOT NULL,
    balance_id uuid,
    plan_status text NOT NULL CHECK (
        plan_status IN ('proposed', 'active', 'completed',
                        'defaulted', 'cancelled')
    ),
    total_amount numeric NOT NULL CHECK (total_amount > 0),
    installment_amount numeric NOT NULL CHECK (installment_amount > 0),
    frequency text NOT NULL,
    start_date date NOT NULL,
    end_date date,
    approved_by uuid,
    approved_at timestamptz,
    financial_assistance_snapshot jsonb NOT NULL DEFAULT '{}',
    UNIQUE (tenant_id, id),
    FOREIGN KEY (tenant_id, patient_id) REFERENCES ehr.patient(tenant_id, id),
    FOREIGN KEY (tenant_id, balance_id) REFERENCES ehr.patient_balance(tenant_id, id),
    FOREIGN KEY (tenant_id, approved_by) REFERENCES ehr.principal(tenant_id, id),
    CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE INDEX transition_episode_patient_idx
    ON ehr.transition_episode(tenant_id, patient_id, occurred_at DESC);
CREATE INDEX discharge_medication_transition_idx
    ON ehr.discharge_medication_list(
        tenant_id, transition_episode_id, status
    );
CREATE INDEX care_registry_status_idx
    ON ehr.care_management_registry(tenant_id, status, risk_tier);
CREATE INDEX remote_patient_data_time_idx
    ON ehr.remote_patient_data(tenant_id, patient_id, observed_at DESC);
CREATE INDEX eligibility_patient_idx
    ON ehr.eligibility_check(tenant_id, patient_id, requested_at DESC);
CREATE INDEX prior_authorization_status_idx
    ON ehr.prior_authorization(tenant_id, patient_id, status);
CREATE INDEX charge_encounter_status_idx
    ON ehr.charge(tenant_id, encounter_id, status);
CREATE INDEX claim_status_idx
    ON ehr.claim(tenant_id, status, submitted_at);
CREATE INDEX remittance_status_idx
    ON ehr.remittance(tenant_id, status, received_at);
CREATE INDEX denial_appeal_status_idx
    ON ehr.denial_appeal(tenant_id, claim_id, status);
CREATE INDEX patient_payment_posted_idx
    ON ehr.patient_payment(tenant_id, patient_id, posted_at);

CREATE OR REPLACE FUNCTION ehr.prevent_transition_rcm_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'submitted or reconciled transition/RCM records are immutable';
END
$$;

CREATE TRIGGER claim_submitted_append_only
BEFORE UPDATE OR DELETE ON ehr.claim
FOR EACH ROW
WHEN (OLD.status IN ('submitted', 'accepted', 'paid', 'partially-paid',
                     'denied', 'voided'))
EXECUTE FUNCTION ehr.prevent_transition_rcm_mutation();

CREATE TRIGGER remittance_reconciled_append_only
BEFORE UPDATE OR DELETE ON ehr.remittance
FOR EACH ROW
WHEN (OLD.status IN ('reconciled', 'entered-in-error'))
EXECUTE FUNCTION ehr.prevent_transition_rcm_mutation();

CREATE TRIGGER payment_posted_append_only
BEFORE UPDATE OR DELETE ON ehr.patient_payment
FOR EACH ROW
WHEN (OLD.status IN ('posted', 'reversed'))
EXECUTE FUNCTION ehr.prevent_transition_rcm_mutation();

DO $$
DECLARE
    tenant_table text;
BEGIN
    FOREACH tenant_table IN ARRAY ARRAY[
        'transition_episode',
        'discharge_medication_list',
        'care_management_registry',
        'sdoh_assessment',
        'interpreter_request',
        'remote_patient_data',
        'post_discharge_outreach',
        'eligibility_check',
        'prior_authorization',
        'charge',
        'claim',
        'claim_line',
        'remittance',
        'remittance_line',
        'denial_appeal',
        'patient_estimate',
        'patient_balance',
        'patient_payment',
        'payment_plan'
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
