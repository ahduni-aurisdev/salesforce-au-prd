# Partner Lead Portal (read-only third-party Lead access on a Public Site)

- **Source:** User request (task brief pasted into a Claude Code session)
- **Author:** Jitendra V
- **Captured:** 2026-11-27
- **Status:** Requirements clarified. Plan not yet approved. No code written.

## Goal

External lead partners log in to a Salesforce Public Site (Guest User, no extra licences, no Experience Cloud users) and **view** the Leads attributed to them. Access is read-only and each company is isolated from the others.

## Confirmed decisions (Jitendra V, 2026-11-27)

| # | Topic | Decision |
|---|-------|----------|
| 1 | Third parties & Lead scope | The existing lead partners (`Partner_Lead_Source__mdt`: MBA Rendezvous, KollegeApply, and future partners). A partner sees every Lead whose `Multi_Select_Lead_Source__c` **includes** its lead source. Leads shared with other partners are visible to each of those partners. |
| 2 | Authentication | Custom login on the Public Site: hashed and salted credentials in a custom object, server-issued expiring session tokens (stored hashed), lockout after repeated failures. The Guest User gets **no** Lead object or sharing access. Lead reads run in Apex system mode, and only after the token is validated server-side. |
| 3 | Logins | One login per company. An admin creates and resets it in Salesforce. No self-service reset. |
| 4 | PII | Show full Email and Phone. |
| 6 | Data model | Only **one** custom object, for credentials (`Partner_Portal_Credential__c`). No separate session object. Session state is stored on the credential record: token hash, issued/expiry time and last activity. This means one active session per company, and a new login ends the previous session. An admin revokes access by clearing the token or unticking Is_Active. |
| 5 | Data range | No date limit and no exclusion of converted Leads **for now** ("keep this for now"). To be revisited. |

## Security note recorded with decision 2

On a Public Site every company shares one Guest User, so Salesforce cannot tell the partners apart. All isolation depends on custom Apex: token validation, the partner filter derived on the server, and field allowlists. This is a known trade-off and was accepted in place of buying licences.

## Open items

- Target org for the first build and validation (expected: au-uat).
- Session lifetime, idle timeout and lockout threshold (proposed defaults: 30-minute idle timeout, 8-hour absolute lifetime, 5 failures → 15-minute lockout).
- Field allowlist per partner (default: Name, Company, Email, Phone, Status, CreatedDate).
- Site name and URL.
