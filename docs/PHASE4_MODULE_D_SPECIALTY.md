# Phase 4D — Specialty and ancillary modules

## 1. Data model

Module D provides a governed `specialty_episode` and specialty-specific entities:

- Emergency Department tracking events
- Perioperative cases, implants, specimens and surgical checklists
- Pregnancy episodes and newborn linkage
- Pediatric guardian authority and growth-chart configuration
- Behavioral-health episodes and Part 2 consent controls
- Dental anatomy findings and procedure-based treatment plans
- Effective-dated MDS/OASIS/hospice/rehab/PACIO assessments
- Telehealth and secure messaging
- Clinical inventory, lot, expiry and UDI data

All tables are tenant-isolated with RLS.

## 2. API contracts

- `POST /v1/specialties/episodes`
- `POST /v1/ed/tracking-events`
- `POST /v1/perioperative/cases`
- `POST /v1/obstetrics/pregnancy-episodes`
- `PUT /v1/pediatrics/{patientId}/profile`
- `POST /v1/behavioral-health/episodes`
- `POST /v1/dental/findings`
- `POST /v1/dental/treatment-plans`
- `POST /v1/ltpac/assessments`
- `POST /v1/telehealth/visits`
- `POST /v1/messages`
- `POST /v1/inventory/items`

Every mutation uses tenant/facility context, idempotency where repeated delivery is
possible, and versioned specialty configuration.

## 3. UI hierarchy

```text
Specialty workspace
├── ED tracking board
│   ├── Triage / reassessment / disposition
│   └── Provisional identity reconciliation
├── Perioperative
│   ├── Pre-op / intra-op / anesthesia / PACU
│   ├── Surgical safety checklist
│   └── Implants / specimens / UDI
├── Obstetrics
│   ├── Pregnancy episode
│   ├── Fetal and labor events
│   └── Delivery / newborn / postpartum handoff
├── Pediatrics
│   ├── Guardian authority
│   ├── Growth charts
│   └── Weight-based dosing
├── Behavioral health
│   ├── DAP/BIRP/GIRP notes
│   ├── Screening / group session
│   └── Part 2 consent and redisclosure
├── Dental anatomy / odontogram / periodontics
├── LTPAC instruments and regulatory submissions
├── Telehealth / secure messaging
└── Inventory / lot / expiry / recall / UDI
```

## 4. RBAC/ABAC matrix

| Action | Nurse | Physician | Specialist | Behavioral clinician | Dentist | Administrator | Patient/proxy |
|---|---:|---:|---:|---:|---:|---:|---:|
| ED triage/tracking | Yes | Yes | Consult | No | No | No | View own |
| Perioperative | Assigned | Lead | Anesthesia/surgeon | No | No | Logistics | No |
| Obstetrics | Yes | Yes | Maternal-fetal | No | No | No | View own/guardian |
| Pediatrics | Yes | Yes | Specialty | No | No | No | Guardian-scoped |
| Behavioral record | Care scope | Medical scope | Specialty | Yes | No | No | Scoped own |
| Dental | Dental nurse | Dental provider | Specialty | No | Yes | Billing scope | View own |
| LTPAC | Yes | Yes | Specialty | Care scope | No | Regulatory | View own/proxy |
| Telehealth | Assist | Yes | Yes | Yes | Yes | Support | Own |
| Inventory | Supply access | Use | Use | No | Use | Manage | No |

Behavioral records require explicit sensitive-category and consent policy evaluation.
Proxy access for minors and guardians is relationship-specific.

## 5. Audit event catalog

- Specialty episode create/change/close
- ED triage, reassessment, disposition and departure
- Provisional identity reconciliation
- Surgical checklist sign and implant/specimen changes
- Obstetric assessment, delivery and newborn link
- Pediatric guardian and confidentiality changes
- Behavioral note, screening, group, consent and redisclosure
- Dental finding, periodontal measurement and treatment plan
- LTPAC instrument submission and rejection
- Telehealth identity, connection and recording action
- Secure message send/read/revoke
- Inventory add/change/lot/expiry/recall/quarantine

## 6. Clinical-safety rules

- ED provisional identity must be reconciled and never silently merged.
- ED reassessment is due according to acuity and local policy.
- Perioperative checklists require sign-off at defined phase boundaries.
- Implant and specimen identity must be closed-loop traceable.
- Pregnancy episodes require explicit newborn linkage and postpartum risk checks.
- Pediatric growth chart standard, release and percentiles must be visible.
- Guardianship is scope and period controlled.
- Part 2 records require valid consent and redisclosure notice.
- Dental tooth numbering and findings use configurable anatomy/terminology.
- LTPAC submissions use approved instrument/version and submission format.
- Telehealth identity verification and patient/provider location are retained.
- Inventory negative quantities are denied; recalls and expiry require quarantine.

## 7. Test cases

### Positive

- ED triage, reassessment and disposition
- Provisional ED identity reconciliation
- Perioperative case with surgical checklist and UDI
- Pregnancy and newborn link
- Pediatric guardian and growth-chart profile
- Behavioral episode with valid consent
- Dental tooth-level finding and treatment plan
- Effective-dated LTPAC assessment
- Video telehealth identity verification
- Secure message and inventory lot tracking

### Negative

- ED disposition before identity reconciliation
- Perioperative checklist missing time-out or sign-off
- Newborn linked to wrong pregnancy
- Pediatric authority outside scope or expired
- Part 2 record without consent
- Dental finding missing tooth/anatomy
- LTPAC expired instrument or submission format
- Telehealth missing identity verification
- Secure message cross-tenant recipient
- Negative inventory quantity

### Safety-critical

- Wrong-patient perioperative case or implant
- Missing surgical count/specimen reconciliation
- Maternal/fetal risk omitted
- Pediatric confidential record disclosed to invalid proxy
- Part 2 redisclosure without notice
- Stale LTPAC instrument
- Dental wrong-tooth procedure
- Telehealth identity mismatch

## 8. Open risks

- Specialty instruments and anatomical notation require local terminology licensing.
- 42 CFR Part 2 redisclosure controls require legal and consent-policy validation.
- Perioperative and obstetric workflows need clinical owner sign-off.
- MDS, OASIS, hospice and PACIO submission specifications vary by jurisdiction.
- Telehealth licensing and patient-location rules vary by state/country.
- Dental CDT and periodontal standards require licensed terminology and mapping.
- Inventory recall, UDI and implant rules require manufacturer/regulatory integration.
