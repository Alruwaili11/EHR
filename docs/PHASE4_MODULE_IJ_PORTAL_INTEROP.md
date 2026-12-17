# Phase 4I/J — Patient portal and interoperability

## 1. Data model

Portal entities:

- Portal accounts
- Proxy/caregiver access
- Appointment requests
- Medication refill requests
- Export jobs
- Patient right-of-access requests

Interoperability entities:

- FHIR access configuration
- SMART client registrations
- C-CDA documents and validation
- Exchange partners
- Exchange messages
- Interface error queues
- Information-blocking exception decisions

## 2. API contracts

### Patient portal

- `POST /v1/portal/identity/start`
- `GET /v1/portal/record`
- `POST /v1/portal/exports`
- `POST /v1/portal/appointment-requests`
- `POST /v1/portal/messages`
- `POST /v1/portal/refill-requests`
- `PUT /v1/portal/consents`
- `POST /v1/portal/proxies`
- `DELETE /v1/portal/proxies/{id}`
- `POST /v1/portal/correction-requests`

### Interoperability

- `GET /fhir/metadata`
- `GET /fhir/{resource}`
- SMART authorization and launch endpoints
- `POST /v1/c-cda/generate`
- `POST /v1/c-cda/validate`
- `POST /v1/interfaces/{partner}/receive`
- `POST /v1/interfaces/{partner}/send`
- `POST /v1/interfaces/messages/{id}/replay`
- `GET /v1/interfaces/errors`
- `POST /v1/information-blocking/decision`

## 3. UI hierarchy

```text
Patient portal
├── Login / MFA / recovery
├── Record summary
├── Document download / export
├── Appointment request and kiosk
├── Secure messaging
├── Refill requests
├── Consent and communication preferences
├── Proxy/caregiver access
├── Language and accessibility controls
└── Correction / access request status

Interoperability operations
├── FHIR/US Core configuration
├── SMART application registration
├── C-CDA validation
├── Partner management
├── Inbound/outbound message monitor
├── Error queue / replay
├── Reconciliation
└── Information-blocking decision
```

## 4. RBAC/ABAC matrix

| Action | Patient | Proxy | Caregiver | Clinician | Interface | Privacy officer |
|---|---:|---:|---:|---:|---:|---:|
| Own record/export | Verified scope | No | No | Clinical scope | Restricted | Oversight |
| Proxy record | No | Scoped/active | Scoped/active | Clinical scope | No | Review |
| Appointment request | Own | Scoped | Scoped | Clinical | No | No |
| Refill request | Own | Scoped | Scoped | Review | Pharmacy | No |
| Send secure message | Own | Scoped | Scoped | Assigned | No | No |
| Consent/preference | Own | Scoped only | Scoped only | View | No | Review |
| FHIR API | SMART patient scope | SMART proxy scope | Restricted | Practitioner scope | Service scope | Oversight |
| C-CDA generate/export | Own request | Scoped | Scoped | Authorized | Partner scope | Review |
| Interface receive/replay | No | No | No | Reviewed | Yes allowlist | Review |

## 5. Audit event catalog

- Portal login, MFA, lockout and recovery
- Patient/proxy chart view and export
- Proxy grant/revoke and consent change
- Appointment request, accept and cancel
- Refill request and clinical decision
- Export request, generation, download and expiry
- FHIR authorization, resource read and SMART launch
- C-CDA generation, validation and export
- Partner activation and configuration change
- Exchange receive/send/reconcile/replay
- Interface error assignment and resolution
- Information-blocking decision and transparency reference
- Patient access request and information-blocking exception

## 6. Safety and privacy rules

### Patient portal

- MFA and verified identity are required for high-risk portal access.
- Export scope is least necessary and must be identity-verified.
- Proxy access is independent of patient account access and time-bounded.
- Minor, capacity and sensitive-record restrictions require policy evaluation.
- Refill requests never act as medication orders until clinician review.
- Corrections create a correction workflow, not silent record overwrite.
- Downloads use malware scan, integrity hash and expiry controls.

### Interoperability

- FHIR profile and USCDI versions are effective-dated and conformance-tested.
- SMART apps require registered scopes and tenant/identity context.
- C-CDA validation results are retained with generated artifact lineage.
- HL7 v2 message payloads are not placed in audit metadata.
- Exchange replay requires original correlation/idempotency and partner validation.
- Interface errors remain in a bounded retry and manual-review queue.
- Information-blocking exception decisions require actor and legal review.
- Patient access rights are evaluated separately from clinical minimum-necessary access.

## 7. Test cases

### Positive

- Verified patient record access
- Proxy scoped record access
- Export FHIR bundle or C-CDA
- Appointment request and clinician response
- Refill request and provider decision
- SMART app registration and patient launch
- C-CDA valid/invalid validation
- Partner inbound/outbound message
- Duplicate replay and reconciliation
- Interface error retry
- Patient access deadline and status

### Negative

- Unverified portal identity
- Expired/revoked proxy
- Export to unverified destination
- Refill accepted without clinician review
- Cross-tenant SMART token use
- Unregistered redirect URI or scope
- Invalid C-CDA payload
- Replay from wrong partner or tenant
- Interface payload containing PHI in audit metadata
- Information-blocking denial without legal review

### Safety-critical

- Proxy reads restricted behavioral health or minor-sensitive record
- Export omits correct restriction categories
- Portal displays wrong-patient medication
- Refill request linked to wrong medication order
- SMART app receives unauthorized bulk data
- Replayed result creates duplicate critical alert
- C-CDA lacks source or version provenance
- Exchange partner sends malformed patient identity

## 8. Open risks

- USCDI, US Core and ONC baseline versions require release-conformance review.
- SMART launch and patient scopes require identity-provider conformance testing.
- C-CDA template and Cures/HL7 validation tools require version pinning.
- Direct and HIE trust relationships require certificate/key governance.
- Information-blocking decisions require jurisdictional/legal review.
- Patient access deadlines and format exceptions vary by law and jurisdiction.
