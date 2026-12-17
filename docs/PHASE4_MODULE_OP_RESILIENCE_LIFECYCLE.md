# Phase 4O/P — Resilience and data lifecycle

## 1. Data model

Resilience entities:

- Downtime events
- Downtime forms
- Offline documents
- Mobile devices
- Backup/restore tests

Lifecycle entities:

- Retention policies
- Retention assignments
- Legal holds
- Legal-hold resources
- Purge requests
- Archive records
- Data-quality issues
- Vendor-exit exports
- Reidentification requests

## 2. API contracts

### Resilience

- `POST /v1/downtime/events`
- `PUT /v1/downtime/events/{id}/mode`
- `POST /v1/downtime/forms`
- `POST /v1/downtime/forms/{id}/reconcile`
- `POST /v1/offline/documents`
- `POST /v1/offline/documents/{id}/sync`
- `POST /v1/mobile/devices/{id}/wipe`
- `POST /v1/backup-restore-tests`

### Lifecycle

- `POST /v1/retention/policies`
- `POST /v1/retention/assignments`
- `POST /v1/legal-holds`
- `POST /v1/legal-holds/{id}/resources`
- `POST /v1/purge-requests`
- `POST /v1/purge-requests/{id}/execute`
- `POST /v1/archive/records`
- `POST /v1/data-quality/issues`
- `POST /v1/vendor-exit/exports`
- `POST /v1/reidentification-requests`

## 3. UI hierarchy

```text
Resilience
├── Downtime declaration
├── Read-only / isolated recovery / paper mode
├── Downtime forms
├── Offline document queue
├── Conflict reconciliation
├── Mobile/MDM device status
├── Remote wipe
├── Restore test evidence
└── Drill/post-review

Data lifecycle
├── Retention policy
├── Record lifecycle assignment
├── Legal hold
├── Archive and restore
├── Purge request and hold check
├── Purge evidence
├── Data-quality issue
├── Vendor-exit export
└── Reidentification approval
```

## 4. RBAC/ABAC matrix

| Action | Clinical leader | Nurse/provider | Operations | Privacy/security | Archivist | Auditor |
|---|---:|---:|---:|---:|---:|---:|
| Declare downtime | Approve | Use mode | Execute | Review | No | Observe |
| Use downtime form | Yes | Yes | Support | Privacy | No | Observe |
| Sync/offline reconcile | Clinical | Clinical | Operations | Audit | No | Review |
| Remote wipe | No | No | Execute | Approve | No | Audit |
| Restore test | No | No | Execute | Approve | Review | Review |
| Retention policy | Clinical | View | Operations | Privacy/legal | Manage | Review |
| Legal hold | No | No | No | Privacy/legal | Manage | Read |
| Purge | No | No | Execute | Dual approval | Manage | Review |
| Archive/restore | No | Clinical read | Operations | Privacy | Manage | Review |
| Vendor exit | No | No | Execute | Privacy/legal | Manage | Validate |
| Reidentify | No | Care justification | No | Approve | No | Audit |

## 5. Audit event catalog

- Downtime declare, mode change and close
- Downtime form create and reconcile
- Offline document create, sync, conflict and authority decision
- Mobile enrollment, wipe and attestation
- Backup/restore test and measured RTO/RPO
- Retention policy and assignment changes
- Legal-hold create, resource add and release
- Purge request, hold check, approval and execution
- Archive, restore and destroy
- Data-quality issue create/resolution
- Vendor-exit export create/validate/download
- Reidentification request and approval

## 6. Safety and lifecycle rules

### Resilience

- Clinical leadership owns activation and recovery mode.
- Offline records are not authoritative until reconciled.
- Downtime forms require two identifiers for high-risk actions.
- Conflict resolution preserves both source and reconciled versions.
- Offline medications/orders require post-sync clinical verification.
- Remote wipe never destroys separately required audit evidence.
- Restore tests measure RTO/RPO against approved objectives.

### Data lifecycle

- Retention periods are jurisdiction and record-type scoped.
- Legal hold overrides purge eligibility.
- Purge requires request, dual approval and hold check.
- Purge execution is recorded with an immutable artifact hash.
- Archive content retains integrity hash and restore status.
- Reidentification requires purpose, legal basis and approval.
- Vendor exit exports are format/version validated and reconciliation-tested.
- Data-quality issues cannot silently alter source clinical truth.

## 7. Test cases

### Positive

- Declare planned downtime and activate offline mode
- Create downtime form and reconcile
- Sync offline document
- Resolve an offline conflict
- Wipe an BYOD/shared device
- Run and pass restore test
- Approve retention policy
- Create active legal hold
- Block purge for held resource
- Archive and restore resource
- Generate validated vendor exit export
- Review reidentification request

### Negative

- Offline document marked authoritative before reconciliation
- Downtime form missing patient identity verification
- Purge approved while active hold exists
- Purge missing dual approval
- Archive missing integrity hash
- Reidentification missing purpose/legal basis
- Restore test missing measured RTO/RPO
- Mobile wipe without authorized actor
- Closed downtime silently mutated

### Safety-critical

- Offline medication MAR reconciled to wrong patient
- Offline order duplicated after sync
- Offline allergy duplicated or omitted
- Reconciled clinical result overwrites a different result
- Purge deletes signed record with legal hold
- Emergency restore exposes another tenant
- Vendor export omits consent or restriction semantics

## 8. Open risks

- Retention periods vary by jurisdiction and record type.
- Legal-hold and records schedules require legal review.
- Offline conflict resolution requires clinical-owner workflow approval.
- Mobile MDM/BYOD capabilities depend on device and jurisdiction.
- RTO/RPO targets require measured acceptance in production.
- Vendor exit format and validation require contractual specifications.
