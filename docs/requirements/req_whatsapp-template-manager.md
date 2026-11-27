# WhatsApp Template Manager (public Site)

- **Source:** written spec pasted in chat by Jitendra Varma (Salesforce developer, AU)
- **Captured:** 2026-11-26
- **Status:** built 2026-11-26; check-only validation in `au-uat` passed (`0Afft000000SXnTCAW`, 43/43 components, 46/46 tests, 98.8% coverage); awaiting deploy approval. Target `au-uat` only (never au-prod for this feature). Setup guide: `docs/integrations/whatsapp-template-manager/README.md`

## Goal

Internal tool on a Salesforce public Site (no Salesforce login) to create and list WhatsApp
message templates on Meta, mirroring WhatsApp Manager's "Create template" flow. Approved templates are
sent later from SFMC (sending is out of scope). Everything lives in Salesforce: UI, API, config, secrets, logs.

## Meta setup (done by the user, tested in Postman)

- Meta app (Business type, WhatsApp use case), dev mode.
- System user with never-expiring token, permission `whatsapp_business_management`.
- System user assigned to each **Messaging account (WABA)** with Full control. Assigning only the
  phone-number "WhatsApp account" is not enough: templates live on the WABA.
- Several AU numbers / WABAs. Templates belong to a WABA, not a phone number.

## Architecture

| Piece | Name |
|---|---|
| UI (Site home page) | Visualforce `WaTemplateManager` |
| REST API (same Site domain) | `WaTemplateApi`, urlMapping `/wa-template-api` |
| Callouts | Named Credential `Meta_Graph` -> External Credential `Meta_WhatsApp` (Custom, principal `Default`, parameter `token`, entered in Setup only) |
| Settings | `WA_Setting__mdt.Default`: `App_Id__c`, `Graph_Version__c` |
| Accounts | `WA_Account__mdt`, one per WABA: `WABA_Id__c`, `Display_Label__c`, `Active__c`, `Sort_Order__c` |
| Admin key | Protected hierarchy custom setting `WA_Admin_Key__c.Key__c` (org default) |
| Audit log | `WA_Template_Log__c` (successful creates) |
| Failure log | `API_Log__c` via existing `ZoomLogger.logFailure` |
| Kill switch | `FeatureFlag.WA_Template_Manager` (deployed **off**) |
| Guest access | Permission set `WA_TEMPLATE_MANAGER_GUEST` |

## Decisions confirmed by the user (2026-11-26)

| # | Question | Decision |
|---|---|---|
| 1 | Target org | `au-uat` (sandbox). au-prod is never touched for this feature. |
| 2 | "Use latest version" | **Both**: Salesforce API **68.0** on all new metadata (overrides CLAUDE.md 64.0 for this feature; both orgs support 68.0). Graph API **v27.0** in `WA_Setting__mdt` (what the user tested in Postman; Meta's versions page lists v26.0 as newest at time of writing). |
| 3 | Brute-force protection | **None.** No lockout, no throttling. |
| 4 | Admin key storage | **Plain key** in a protected hierarchy custom setting (changes original spec, which stored a SHA-256 hash in `WA_Setting__mdt`). User chooses and enters the value in Setup. Never written to any file. |
| 5 | Feature flag + logging | Yes: `FeatureFlag.WA_Template_Manager` deployed false; failures to `API_Log__c` via `ZoomLogger`. |
| 6 | Delete | **Removed from scope.** No `action=delete` endpoint, no Delete button. Templates are deleted in WhatsApp Manager if ever needed. |

### Consequences recorded

- Anyone with access to Setup > Custom Settings (admins / "View All Custom Settings") can read the key.
  "Protected" visibility only hides values in managed packages; in this unmanaged org it does not.
- With no throttling, the key is the only protection on a public endpoint that can create
  Meta templates. Use a long random key, rotate it when people leave, and switch the feature flag off
  when the tool is not in use.

## Meta rules enforced server-side (from Meta docs, read 2026-11-26)

- Name: `^[a-z0-9_]+$`, max 512. (Meta: a deleted approved name can't be reused for 30 days - shown as info in the UI.)
- Language: one of Meta's 118 supported codes.
- Header (Marketing/Utility only): TEXT (max 60, max one `{{1}}` with sample, no Markdown characters, no newline),
  IMAGE (jpeg/png), VIDEO (mp4), DOCUMENT (pdf) with `example.header_handle`, LOCATION (no example).
- Body: max 1024, positional `{{n}}` sequential from 1 with no gaps, not at start or end, one sample per variable.
- Footer: max 60, no variables.
- Buttons: max 10 total; QUICK_REPLY max 10, URL max 2 (url max 2000, optional single `{{1}}` at the end + example),
  PHONE_NUMBER max 1 (max 20 chars), COPY_CODE max 1 (Marketing only, example max 20); text max 25;
  quick replies must be one contiguous group (before or after the other buttons).
- Authentication: BODY `add_security_recommendation`, FOOTER `code_expiration_minutes` 1-90,
  one OTP button COPY_CODE or ONE_TAP (`supported_apps` with `package_name` max 224 and `signature_hash` exactly 11 chars).
- Upload: Resumable Upload, file types pdf/jpeg/png/mp4, capped at 4 MB (Apex heap/callout limits).
- Create rate limit: 100 templates per Messaging account per hour (Meta).

## Out of scope

Sending, deleting templates, carousel, limited-time offer, catalog, flows templates, GIF headers (Marketing Messages API only),
named parameters, template editing.

## CLAUDE.md deviations (justified)

- API version 68.0 instead of 64.0 (user decision #2).
- No `@TestSetup` with 200 records: the feature stores no business records that tests read; tests use
  `@TestVisible` config overrides and a 200-template bulk list scenario instead.
- `WaTemplateApi` returns untyped `components` (Meta's component schema is polymorphic, e.g. button `example`
  is an array for URL and a string for COPY_CODE, which typed `JSON.deserialize` can't represent).
  Top-level request/response shapes are typed.
