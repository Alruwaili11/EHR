# Phase 3 — Security and permissions implementation

## Permission matrix

| Capability | Patient | Caregiver | Nurse | Charge nurse | Provider | Resident | Admin | Billing | Lab | Pharmacy | Auditor | Privacy | Security |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Search patient | Own | Assigned | Yes | Yes | Yes | Scoped | No | Own/ref billing | Routed | Routed | Read | Read | Read |
| Read chart | Own | Scoped | Assigned | Assigned | Privileged | Supervised | No | No | Scoped | Scoped | Audit | Privacy | Audit |
| Write demographics | Own limited | No | Assigned | Assigned | Yes | Draft | Limited | Limited | No | No | No | No | No |
| Sign note | No | No | Nursing scope | Nursing scope | Yes | Cosign | No | No | No | No | No | No | No |
| Medication order | No | No | No | No | Yes | Proposed/cosign | No | No | No | Dispense | No | No | No |
| Medication administer | No | No | Yes | Yes | As assigned | Supervised | No | No | No | No | No | No | No |
| Break-glass | No | No | Scoped | Scoped | Scoped | Scoped | No | No | No | No | No | Review | Review |
| Consent/proxy | Own | Scoped | No | No | Treatment | No | No | No | No | No | No | Yes | No |
| Role assignment | No | No | No | No | No | No | Recommend | No | No | No | No | No | Yes |
| Policy/key change | No | No | No | No | No | No | No | No | No | No | No | Recommend | Yes |
| Export/report | Own limited | No | Scoped | Scoped | Scoped | Scoped | Scoped | Scoped | Scoped | Scoped | Yes | Yes | Yes |

The table is a default policy starting point. Tenant, facility, unit, encounter,
consent, sensitive-category, purpose, assurance and supervision conditions must
be evaluated by policy enforcement code. It does not grant broad chart access.

## Authentication implementation pattern

The identity provider must validate issuer, audience, nonce/state, signature
algorithm, token lifetime and revocation status. An application session is not
trusted until tenant membership and facility assignments are resolved from
governed server-side records.

```java
@Component
public class WorkforceAccessPolicy {

    public AccessDecision authorize(AccessRequest request) {
        if (request.tenantId() == null || request.principalId() == null) {
            return AccessDecision.deny("IDENTITY_CONTEXT_REQUIRED");
        }
        if (!request.mfaVerified() && request.permission().isHighRisk()) {
            return AccessDecision.deny("MFA_REQUIRED");
        }
        if (!roleService.hasActivePermission(
                request.tenantId(),
                request.principalId(),
                request.permission(),
                request.occurredAt())) {
            return AccessDecision.deny("PERMISSION_DENIED");
        }
        if (!abacEngine.evaluate(request)) {
            return AccessDecision.deny("ABAC_DENIED");
        }
        if (sensitiveCategoryService.requiresConsent(request)
                && !consentService.isActive(request)) {
            return AccessDecision.deny("CONSENT_REQUIRED");
        }
        return AccessDecision.allow();
    }
}
```

OIDC and SAML exchanges should use short-lived access tokens, server-side session
revocation, MFA elevation for high-risk actions, and strict CSRF/CORS/cookie
controls. Service-account credentials require an expiration date and endpoint/
operation allowlist.

## Break-glass implementation pattern

Break-glass is patient-specific and temporary. It is not an authorization bypass:
sensitive category, legal prohibition and consent constraints remain enforceable.

```java
public BreakGlassGrant activate(BreakGlassRequest request) {
    requirePermission(request.actor(), "break_glass.activate");
    requireActivePatient(request.patientId());
    requireNonEmptyReason(request.reason());
    requireDurationWithinMaximum(request.expiresAt());
    requireNoLegalBlock(request.tenantId(), request.patientId(),
                        request.requestedCategory());

    BreakGlassGrant grant = repository.create(request);
    auditService.emit(AuditEvent.breakGlassActivated(grant));
    return grant;
}
```

Each activation must emit an audit event, impose a maximum duration, notify or
create a review task, and prevent a grant from authorizing merges, policy changes,
or disclosures prohibited by law or consent.

## PHI-safe audit implementation pattern

Audit events are append-only in PostgreSQL and must also be delivered to an
external immutable sink. Application code must avoid note bodies, identifiers,
passwords, access tokens and raw clinical payloads.

```java
auditSink.emit(AuditEvent.builder()
    .tenantId(actor.tenantId())
    .facilityId(request.facilityId())
    .actorPrincipalId(actor.principalId())
    .patientId(reference.patientIdSafe())
    .action(request.action())
    .resourceType(reference.resourceType())
    .resourceId(reference.resourceId())
    .outcome(decision.outcome())
    .reasonCode(decision.reasonCode())
    .purpose(request.purpose())
    .policyVersion(policy.version())
    .correlationId(request.correlationId())
    .sourceService("ehr-clinical")
    .priorEventHash(chain.latestHash())
    .build());
```

The database trigger rejects updates and deletes. Hash verification is a periodic
integrity check, not a replacement for external tamper-evident storage.

## Envelope encryption implementation pattern

Use tenant-, environment-, purpose-, record-, and field-bound context. Ciphertext
formats include an explicit version. Exact-match identifier indexes use keyed
HMAC with key scopes managed separately from application credentials.

```java
Ciphertext encryptSensitiveField(FieldEnvelope request) {
    KeyScope scope = keyService.resolve(
        request.tenantId(),
        request.environment(),
        request.fieldPurpose());

    return encryptor.encrypt(
        request.plaintext(),
        EncryptContext.builder()
            .tenantId(request.tenantId())
            .keyScopeId(scope.id())
            .cipherFormatVersion(scope.cipherFormatVersion())
            .recordId(request.recordId())
            .fieldName(request.fieldName())
            .purpose(request.fieldPurpose())
            .build());
}
```

## Audit event catalog

Minimum events:

- Authentication, MFA, session, lockout and account recovery
- Patient search and chart view
- Clinical create, edit, amend, addendum and entered-in-error
- Print, export and report access
- Merge proposal, approval, execution and reversal
- Consent, proxy and break-glass changes
- Medication, allergy, order and critical-result actions
- Role, policy, key and configuration changes
- Interface receive, replay, failure and reconciliation

## Test cases

- User without a required permission receives deny
- MFA elevation is required for high-risk access
- Cross-tenant role and facility assignments are denied
- Trainee cannot sign without valid cosign
- Break-glass expires and is patient/facility scoped
- Break-glass cannot override Part 2 or local legal restrictions
- Self-approval is denied for merge and policy/key changes
- Audit update and delete are rejected
- Audit metadata contains no tokens, identifiers or clinical payload
- Ciphertext key scope and record context cannot be reused across tenants
- Session revocation invalidates subsequent requests

## Open risks and review requirements

- OIDC/SAML issuer, MFA, account recovery and JIT-provisioning configuration
  require identity-provider-specific threat modeling.
- Tenant-specific consent semantics and legal blocks require legal/clinical review.
- Privileged role assignment and key management require dual control.
- An external immutable audit sink, periodic hash checkpoints and key recovery
  procedures remain production prerequisites.
- Session-device and IP-risk attributes need privacy and false-positive evaluation.
- Break-glass duration, review SLA and escalation require facility policy approval.
