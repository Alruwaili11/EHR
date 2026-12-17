# Phase 4Q/R/S — Governance, validation and non-functional evidence

## 1. Data model

Governance entities:

- Change requests
- Releases
- Training records
- Cutover plans
- Feedback records

Validation entities:

- Requirements
- Test evidence
- NFR measurements
- Production gates
- Migration reconciliation
- Hypercare issues

## 2. API contracts

- `POST /v1/change-requests`
- `POST /v1/releases`
- `POST /v1/training-records`
- `POST /v1/cutover-plans`
- `POST /v1/requirements`
- `POST /v1/test-evidence`
- `POST /v1/nfr/measurements`
- `POST /v1/production-gates`
- `POST /v1/feedback`
- `POST /v1/migration-reconciliation`
- `POST /v1/hypercare/issues`

## 3. UI hierarchy

```text
Governance
├── Change-control board
├── Release promotion
├── Training / super-user competency
├── Cutover / coexistence
├── Rollback and stop criteria
├── Feedback / optimization
└── Hypercare

Validation
├── Requirement traceability
├── Test evidence
├── Safety-critical regression
├── Interface / negative testing
├── Migration reconciliation
├── Accessibility evidence
├── Security/penetration evidence
├── NFR measurements
└── Production gate
```

## 4. RBAC/ABAC matrix

| Action | Change owner | Clinical leader | Validation | Privacy/security | Operations | Auditor |
|---|---:|---:|---:|---:|---:|---:|
| Change request | Create/manage | Clinical approve | Verify | Approve | Implement | Read |
| Release promote | Manage | Clinical sign | Execute | Security sign | Deploy | Read |
| Training | Assign | Clinical owner | Record | Privacy | Operations | Read |
| Cutover | Coordinate | Go/no-go | Validate | Security/privacy | Execute | Observe |
| Requirements | Propose | Own clinical | Verify | Review | Review | Read |
| Test evidence | Upload | Clinical sign | Create | Security sign | Execute | Read |
| NFR evidence | Coordinate | Clinical | Measure | Security | Operations | Review |
| Production gate | Coordinate | Sign | Recommend | Sign | Sign | Read |
| Migration reconcile | Coordinate | Clinical | Test | Privacy | Operations | Review |

## 5. Audit event catalog

- Change request create/approve/implement/rollback/close
- Release build/promote/deploy/rollback
- Training assignment/completion/expiration
- Cutover approval/coexistence/go-live/rollback
- Requirement create/approve/verify/retire
- Test evidence create/pass/fail/waive
- NFR measurement and accepted risk
- Production gate approve/deny/waive
- Migration reconciliation and unresolved count
- Hypercare issue create/mitigate/resolve
- Feedback receive/plan/implement/close

## 6. Validation and safety rules

- Requirement-to-test traceability is versioned.
- Terminal test/NFR/gate evidence cannot be silently altered.
- Safety-critical medication, allergy, patient matching and MAR tests require
  clinical sign-off.
- Interface tests include malformed, duplicate, out-of-order and replay scenarios.
- Migration reconciliation includes semantic counts and unresolved mismatches.
- Cutover requires stop criteria and rollback plan.
- Production gate waiver requires named approver and reason.
- NFR acceptance requires evidence, environment and measured target.
- WCAG review is release-gated.
- Penetration and security evidence is not a substitute for clinical safety review.

## 7. Test cases

### Positive

- Create approved change and release
- Complete role training
- Build traceability matrix
- Pass unit/integration/clinical/interface/load/accessibility tests
- Run migration reconciliation
- Meet availability, RTO/RPO and latency targets
- Complete cutover and hypercare
- Approve production gate

### Negative

- Change approved without rollback plan
- Release promoted without security/clinical gate
- Test evidence changed after pass/fail/waive
- NFR failed but silently accepted
- Cutover missing stop/rollback criteria
- Production gate waived without reason
- Migration reconciliation unresolved mismatch
- Cross-tenant validation evidence

### Safety-critical

- Medication/allergy/MAR regression failure
- Wrong-patient EMPI merge test failure
- Critical-result closure test failure
- Consent/Part 2 test failure
- Downtime offline reconciliation conflict
- Audit tamper gap
- Accessibility blocking defect
- Restore test outside RTO/RPO

## 8. Open risks

- Governance bodies and required signers vary by organization and jurisdiction.
- WCAG, security and regulatory evidence must be updated for each release.
- Clinical sign-off must remain independent from software implementation ownership.
- NFR targets require environment, load and capacity context.
- Migration assurance requires clinical and operational reconciliation, not row counts.
- Certification evidence, if pursued, requires an authorized certification body/vendor process.
