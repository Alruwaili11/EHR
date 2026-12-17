# Phase 4K/L — Security, privacy, compliance and clinical safety

## 1. Data model

Security and compliance entities:

- Risk analyses
- Vendor agreements
- Access reviews
- Security incidents
- Breach assessments
- 42 CFR Part 2 segments
- EPCS events

Clinical safety and AI entities:

- Patient safety events
- Root-cause analyses
- SAFER evidence and attestations
- CDS rule releases
- AI model releases
- AI-generated outputs

## 2. API contracts

### Security and privacy

- `POST /v1/risk-analyses`
- `POST /v1/vendor-agreements`
- `POST /v1/access-reviews`
- `POST /v1/security-incidents`
- `POST /v1/breach-assessments`
- `POST /v1/part2/segments`
- `POST /v1/epcs/events`

### Safety and AI

- `POST /v1/patient-safety-events`
- `POST /v1/root-cause-analyses`
- `POST /v1/safer-evidence`
- `POST /v1/cds-rule-releases`
- `POST /v1/ai-model-releases`
- `POST /v1/ai/generated-output`
- `POST /v1/ai/generated-output/{id}/review`

## 3. UI hierarchy

```text
Compliance operations
├── Risk analysis
├── BAA/DPA/vendor review
├── Access recertification
├── Security incident
├── Breach assessment
├── Part 2 segment / redisclosure
├── Break-glass review
└── EPCS event review

Clinical safety
├── Safety event reporting
├── Near-miss / sentinel review
├── Root-cause analysis
├── SAFER evidence / attestation
├── CDS rule release
├── Alert override metrics
├── AI model release
├── Generated-output review
└── Omission/hallucination monitoring
```

## 4. RBAC/ABAC matrix

| Action | Security officer | Privacy officer | Clinical safety | Provider | Auditor | AI reviewer |
|---|---:|---:|---:|---:|---:|---:|
| Risk/vendor | Manage | Review | Review | No | Read | No |
| Access review | Manage | Approve | No | Self-review | Read | No |
| Security incident | Lead | Privacy | Clinical risk | Report/review | Read | No |
| Breach decision | Technical | Lead | Clinical | No | Read | No |
| Part 2 segment | No | Policy | Clinical | Authorized | Read | No |
| EPCS event | Technical | Privacy | Pharmacy | Prescriber | Audit | No |
| Safety event | No | Privacy | Lead | Report | Read | No |
| RCA | No | Review | Lead | Contribute | Read | No |
| SAFER evidence | Technical | Privacy | Clinical owner | Sign | Read | No |
| CDS release | No | Privacy | Clinical/safety | Use | Read | No |
| AI release/output | Technical | Privacy | Clinical/safety | Human review | Read | Yes |

## 5. Audit event catalog

- Risk analysis create/change/approval/expiration
- Vendor agreement create/change/termination
- Access review and role recertification
- Security incident create, containment and resolution
- Breach assessment and notification decision
- Part 2 segment/consent/redisclosure action
- EPCS identity, MFA, signing and send event
- Safety event report and RCA action
- SAFER evidence and attestation
- CDS rule submission, approval, activation and suspension
- Alert override and alert-fatigue metric
- AI model/prompt release and suspension
- AI PHI redaction, generated output and human review
- Clinically significant omission or hallucination flag

## 6. Safety and compliance rules

- Breach determinations require explicit jurisdiction and legal review status.
- Security incidents and breach assessments are not combined without lineage.
- Vendor agreements require effective terms and incident obligations.
- 42 CFR Part 2 segmentation cannot be bypassed by break-glass.
- EPCS actions require MFA, identity assurance and signing/certificate provenance.
- Safety-event summaries must avoid unnecessary identifiers in reports.
- RCA closure requires approved action plan and accountable owner.
- SAFER evidence must remain effective-dated and evidence graded.
- CDS releases require clinical/safety owner and device-boundary assessment.
- AI output with clinically significant risk requires human review.
- AI calls require approved PHI-redaction and model/prompt/version audit.
- AI omissions and hallucinations do not become clinical truth automatically.

## 7. Test cases

### Positive

- Create approved risk analysis
- Create incident and breach assessment
- Segment Part 2 record
- Complete EPCS event with MFA
- Report near-miss and perform RCA
- Attest SAFER practice
- Approve CDS rule release
- Approve AI model release
- Human-review AI output
- Flag omission or clinically significant hallucination

### Negative

- Breach assessment missing legal basis
- Vendor agreement missing data/residency terms
- EPCS signing without MFA
- Part 2 redisclosure without consent
- Safety event missing summary
- RCA closure missing action plan
- CDS output outside approved rule release
- AI output clinically significant but unreviewed
- PHI redaction failure
- Closed governance record silent mutation

### Safety-critical

- CDS hard-stop bypass
- Alert fatigue hidden override
- Wrong-patient AI summary
- Clinically significant omission not flagged
- Ambient AI fabricated treatment/diagnosis
- Wrong model/prompt release used
- 42 CFR Part 2 record exposed through AI or export

## 8. Open risks

- Security and breach rules vary by jurisdiction and contract.
- BAA/DPA and subprocessor terms require legal/vendor review.
- EPCS implementation requires DEA/identity provider and certificate validation.
- 42 CFR Part 2 redisclosure requirements require legal review.
- SAFER evidence grading requires clinical safety governance.
- FDA device-boundary classification requires feature-specific legal/regulatory review.
- AI safety evaluation requires representative datasets and bias monitoring.
- No governance table itself constitutes certification or approval.
