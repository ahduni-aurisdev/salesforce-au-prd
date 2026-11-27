# MBA Rendezvous: real-time lead API integration

| | |
|---|---|
| Source | Email thread "Requirements from our end", 5 Nov 2026 to 16 Nov 2026 |
| Requested by | Amit Mehta (AMSoM marketing), Lakshmi (MBA Rendezvous) |
| Captured | 2026-11-16 by Jitendra V |
| Org | `au-prod` (salesforce.admin@ahduni.edu.in, Production) |
| Status | Plan drafted, awaiting approval |

## Requirement

Ahmedabad University (Amrut Mody School of Management) has partnered with MBA Rendezvous, an MBA lead portal. MBA Rendezvous wants to push leads into our Salesforce in real time over an API. Once we share the API details, they will send a test lead.

Fields they proposed: course/programme name, source, name, phone, email, state, city.

## Current state (as found on 2026-11-16)

- Aggregator leads already arrive through the existing Apex REST endpoint `POST /services/apexrest/saveLead` (`saveWebsiteLead.cls`).
- Each partner is identified by a `typeOfForm` value. Its JSON-to-Lead mapping and Lead Source come from `WebFormFieldMapping__mdt`, which means a new partner needs configuration only, not new Apex.
- Existing partners on this pattern include KollegeApply (about 21.9k leads in 180 days), Careers360 UG (about 16.6k) and Careers360 PG (about 3.7k).
- The `Career_360PGQueries` mapping in the org has 12 records (admissionYear, city, department, email, firstName, lastName, collegeOrUniversity, phone, programmeInterestedIn mapped twice, state, url). That matches the MBA Rendezvous field list almost exactly.
- Duplicates are handled by `handleDuplicateLeadDefault` (Masters): a match on phone, email and programme updates the existing Lead and appends the new source to `Multi_Select_Lead_Source__c` / `Most_Recent_Lead_Source__c`.
- Partner authentication: each existing partner has its own Connected App (`Careers360_Integration`, `Shiksha_Integration`, `SaveLead`). Careers360's app grants `Full` plus many other scopes, which is more access than a write-only lead feed needs.

## Proposed approach (config-only, no Apex change)

1. **Lead Source value**: add `MBA_Rendezvous` to the LeadSource picklist, `Multi_Select_Lead_Source__c` and `Most_Recent_Lead_Source__c`. These must be retrieved first because they are not in source control.
2. **Field mapping**: create `WebFormFieldMapping__mdt` records with `TypeOfForm__c = LeadSourceGroup__c = MBA_Rendezvous` and `Department__c = Masters`, cloned from `Career_360PGQueries`.
3. **Authentication**: create a dedicated Connected App `MBA_Rendezvous_Integration` using the OAuth 2.0 Client Credentials flow with `api` scope only. It runs as a low-privilege integration user that can create and edit Leads, with IP ranges restricted if MBA Rendezvous can provide them. One credential per partner, so it can be revoked without affecting the others.
4. **Reporting**: add an MBA Rendezvous filter or report to the AMSoM lead reports, if the business wants one.

## JSON contract to share with MBA Rendezvous

```json
POST {instance}/services/apexrest/saveLead
Authorization: Bearer <access_token>
Content-Type: application/json

{
  "department": "Masters",
  "typeOfForm": "MBA_Rendezvous",
  "firstName": "Test",
  "lastName": "Lead",
  "email": "test.lead@example.com",
  "phone": "9999999999",
  "programmeInterestedIn": "Master of Business Administration",
  "state": "Gujarat",
  "city": "Ahmedabad",
  "admissionYear": "2027",
  "collegeOrUniversity": "Optional",
  "url": "Optional: portal page / campaign URL"
}
```

Success response: `{"leadId": "00Q..."}`

## Confirmed decisions (Jitendra V, 2026-11-16)

| # | Topic | Decision |
|---|---|---|
| 1 | Connection method | Option A: existing `/services/apexrest/saveLead` with OAuth through a Connected App. No new Apex. |
| 2 | Programmes | All Masters programmes (the 7 active `Master of ...` values of the restricted picklist `Preferred_Programme__c`). |
| 3 | Admission year | Partner sends it. If they don't, the existing default applies. |
| 4 | Assignment | Standard Masters Lead assignment rule. |
| 5 | Duplicates | Existing `handleDuplicateLeadDefault` behaviour; MBA_Rendezvous is appended to `Multi_Select_Lead_Source__c`. |
| 6 | Notification | Email to salescloudsupport@ahduni.edu.in for each MBA Rendezvous lead. |
| 7 | Reporting | Deferred. |
| 8 | Rollout | `au-uat` (sandbox `hlisuat`) first, then `au-prod` with separate approval. |

## Findings during build (2026-11-16)

- **The default admission year comes from Custom Label `Admission_Year`, not custom metadata.** au-prod = `Admission Year - 2027`; au-uat = `Admission Year - 2026` (stale).
- **`Admission_Year__c` and `Preferred_Programme__c` are restricted picklists.** The partner must send exact values (`Admission Year - 2027`, `Master of Business Administration`); anything else fails the insert.
- **Duplicate behaviour detail:** the match key is phone (partial match), email, department, programme and admission year. If the matched Lead has a Registration Number, only the multi-source and most-recent source fields are updated. Otherwise every mapped field **and LeadSource** are overwritten with the new submission. This is the same as for every other partner, and unchanged.
- **Salesforce Integration licences: 5 of 5 used in au-prod and au-uat.** A dedicated API-only user for MBA Rendezvous is not possible without freeing or buying a licence.
- Existing partners each have a dedicated integration user plus Connected App (Careers360, Shiksha, website).
- Notification pattern to follow: `API_Log_Notify_Zoom_Integration_Errors` (emailSimple, recipient from a Custom Label, fault path logs to `API_Log__c`).
- au-uat backup taken to `backup/au-uat_2026-11-16_mba-rendezvous/`.

## Revised decisions (Jitendra V, 2026-11-16, second round)

These replace decisions 1 and 6 above.

| # | Topic | Decision |
|---|---|---|
| 1 | Connection method | **Option B: public Salesforce Site webhook with an API key.** It runs as the Site guest user, so no integration licence or Connected App is needed. Reason: all 5 Integration licences are in use. |
| 6 | Notification | **None.** The email Flow and Custom Label are dropped from scope. |
| - | Lead Source value | "MBA Rendezvous". The partner's own source value is not stored. |
| - | au-uat Admission_Year label | Jitendra will update it manually. Out of scope for this build. |

## Third round (Jitendra V, 2026-11-16)

- **`saveWebsiteLead` is not touched.** A separate, self-contained class implements the Masters rules for this partner.

## Build (2026-11-16)

| Component | Purpose |
|---|---|
| `MBARendezvousLeadWebhook` (+ Test) | `POST /services/apexrest/partner/mbarendezvous/lead`. Checks the feature flag and the `X-Api-Key` header against a SHA-256 hash, parses one object or a list of up to 50, and returns a JSON result. Logs failures to `API_Log__c` via `ZoomLogger`, never logging request bodies. |
| `MBARendezvousLeadService` (+ Test) | Validation, mapping from `WebFormFieldMapping__mdt`, a bulk duplicate check (1 Lead SOQL) and a single upsert. Runs `without sharing`, with the reason documented in the class. |
| `Partner_Webhook_Config__mdt` + record `MBA_Rendezvous` | Stores only the SHA-256 hash of the partner API key. The key itself is never in source. Each org gets its own key. |
| `FeatureFlag.MBA_Rendezvous_Lead_Webhook` | On/off switch, deployed **off** (`false`). |
| `WebFormFieldMapping` × 11 (`*_MBA_Rendezvous`) | JSON-to-Lead field mapping. Lead Source group = "MBA Rendezvous". |
| `WebFormFieldMapping__mdt.LeadSourceGroup__c` | New restricted picklist value "MBA Rendezvous". |
| LeadSource standard value set, `Lead.Multi_Select_Lead_Source__c`, Masters record type | New value "MBA Rendezvous". |
| Site `MBA_Rendezvous_Webhook` (`/mbarendezvous`) + permission set `MBA_RENDEZVOUS_WEBHOOK_ACCESS` | Public endpoint. The permission set gives the guest user access to the webhook class only. |

### Behaviour differences from `saveWebsiteLead`

These are all intentional.

- Converted Leads are never matched as duplicates, because updating them would fail.
- Phone matching compares digits only (the incoming 10-digit mobile against the stored phone).
- Strict input validation: an Indian 10-digit mobile number, an exact Masters programme, and an admission year given as `2027` or `Admission Year - 2027`.
- When the same lead appears twice in one request, the second copy is rejected.

### Validation (au-uat, dry run)

Deploy ID `0Afft000000R9VRCA0`. 22 of 22 tests passed; coverage was 94.1% (service) and 88.2% (webhook).

### Pre-existing issue found

`WebFormFieldMapping__mdt.LeadSourceGroup__c` has an inactive value `Website_CLeFEDBrochures` whose label duplicates the active value `Website_CLeFBrochures`. The Metadata API refuses any deploy of this field until the label is made unique. This is true in both au-uat and the repo.

**Decision (Jitendra V, 2026-11-16): option (b).** The duplicate label is left as it is. Jitendra added "MBA Rendezvous" to `LeadSourceGroup__c` by hand in au-uat (verified by retrieve: 51 values, previously 50). The field is excluded from the deploy, and **the same manual step is required in au-prod before the production deploy.** The repo copy of the field includes the new value so that it matches the org.

Revalidated without the field: au-uat dry run `0Afft000000R86NCAS`, 22 of 22 tests passed, coverage 94.1% (service) and 88.2% (webhook).

## Change request (Jitendra V, 2026-11-16, after the au-uat deploy)

| Change | Decision |
|---|---|
| `collegeOrUniversity` | Removed from the API. Mapping record `WebFormFieldMapping.College_MBA_Rendezvous` is deleted. If the key is sent, it is ignored. |
| `programmeInterestedIn` | Optional. If it is not sent, a **new** Lead gets "Master of Business Administration", so the course-based Masters round robin (`LeadHelper.leadAssignmentForMastersByCourse`) still assigns a counsellor. A blank programme would leave the Lead with the Site default owner. |
| Duplicates when no programme is sent | Matched on email, phone and admission year against **any** Masters programme. The existing Lead **keeps its programme** and is not overwritten to MBA. When a programme is sent, matching still includes it. |

Validation: au-uat dry run `0Afft000000RAPtCAO`, 25 of 25 tests passed, service coverage 94.2%. Backup of the deployed v1 is in `backup/au-uat_2026-11-16_mba-rendezvous_v1/`.

## Switch to OAuth integration user (Jitendra V, 2026-11-17)

**Decision:** a token-based approach, like Auris, replaces the public-site webhook. The reason is that it is more secure.

| Topic | Decision |
|---|---|
| Licence | Free the never-used `sf.integration@ahduni.edu.in`. The impact check in both orgs found no owned records, no logins, no extra permission sets, no groups, no scheduled jobs, and no references in source. Create a **new** dedicated user, `mbarendezvous.integration@ahduni.edu.in` (`.hlisuat` in au-uat), with profile Salesforce API Only System Integrations. |
| OAuth flow | **Client credentials.** Note that Auris itself uses the username-password flow, so "same as Auris" was read as "token-based, with a dedicated Connected App and integration user". |
| Connected App | `MBA_Rendezvous_Integration`: client credentials, run-as the integration user, scope `Api` only. IP relaxation is BYPASS until MBA Rendezvous gives its IPs. |
| Access | Permission set `MBA_RENDEZVOUS_API_ACCESS` grants class access to `MBARendezvousLeadWebhook` only, with no object or field permissions. |
| Endpoint | `POST https://<my-domain>.my.salesforce.com/services/apexrest/partner/mbarendezvous/lead` with `Authorization: Bearer <token>`. The API-key check is removed; guest calls are refused with a 401. The lead logic is unchanged. |
| Public route | The Site `MBA_Rendezvous_Webhook` is **deactivated, not deleted**. The guest permission set keeps its record but has no class access. `Partner_Webhook_Config__mdt` stays unused in au-uat. All of these are removed from the repo and will not go to au-prod. |

au-uat state before the change: the public Site was live (flag on, guest assigned, 6 test Leads). Backup: `backup/au-uat_2026-11-17_mba-rendezvous_v2/`. Dry run `0Afft000000RGjpCAG`: 24 of 24 tests passed, coverage 88.3% (webhook) and 94.2% (service).

**Partner impact:** the test URL and key sent to MBA Rendezvous stop working when this is deployed. A corrected email with the token instructions is required.

**Confirmed (Jitendra V, 2026-11-17):**
- Keep the separate class (option B), not the Auris class `saveWebTo_YourProfileData` and not `/saveLead`. `saveWebTo_YourProfileData` needs an Auris `registrationNumber` and Auris form types, so it does not fit enquiry leads.
- The OAuth flow is **client credentials**: MBA Rendezvous receives only the client ID and secret, never the user password. This uses the same Connected App and integration-user setup as Auris; only the grant type differs.
- The integration user is **generic and shared by partners**: `partner.integration@ahduni.edu.in` ("Partner Integration User"). Each partner gets its own OAuth app and its own permission set. Renaming the user later does not break the integration, but the username must also be updated in the repo copy of the OAuth app metadata.

**au-uat done (2026-11-17):** `sf.integration` deactivated, Partner Integration User `005ft000000dUB7AAM` created, OAuth version deployed (`0Afft000000RHETCA4`), Site inactive, old public URL returns 401.

**Blocker:** this org cannot create new Connected Apps ("You can't create a connected app. To enable connected app creation, contact Salesforce Customer Support"). The decision is to use an **External Client App** `MBA_Rendezvous_Integration` with the client credentials flow, run-as Partner Integration User, scope `api`. It is created in Setup by Jitendra, because its consumer secret is generated there. Afterwards its metadata is retrieved into the repo, without secrets.

**Update (2026-11-17):** Claude created the ECA by deploy instead of in Setup (deploy `0Afft000000RK2gCAG`), and the client secret is required. `MBA_RENDEZVOUS_API_ACCESS` is assigned to the Partner Integration User.

**End-to-end test, au-uat (2026-11-18): passed.**
- The token was issued as the Partner Integration User, with scope `api`.
- The API returned 200 `created` for test Lead `00Qft000002vP5NEAU`.
- The Lead was saved correctly: LeadSource MBA Rendezvous, record type Masters, MBA as the default programme, Admission Year 2027, and a +91 phone.
- No token, a fake token or a wrong secret is refused with 401 / 401 / `invalid_client`.
- The Lead owner stayed as the Partner Integration User. This happens in the **sandbox only**: au-uat counsellor emails end in `.invalid`, so `LeadAssignmentRule__mdt` emails match nobody. In au-prod the same rule assigns MBA leads to Farheen Qureshi and Khushi Patel.
- The partner docs in `docs/integrations/mba-rendezvous/` are updated for OAuth.
- **Decision (Jitendra V, 2026-11-18):** owner assignment is not tested in au-uat. It is checked in au-prod with the first test lead after the production deploy; the owner must be Farheen Qureshi or Khushi Patel.

**Reusing `Partner_API_Access` was considered and rejected (2026-11-18).** That ECA runs as `salesforce.admin`, a System Administrator, and is shared with Univiser. Reusing it would give MBA Rendezvous admin API access, a shared secret and a mixed audit trail. Apps cost no licence, so each partner gets its own ECA on the shared Partner Integration User. Moving `Partner_API_Access` off the admin user is recommended as a separate change.

**Least-privilege profile (Jitendra V approved, 2026-11-18):**
- *Problem:* the shared profile `Salesforce API Only System Integrations` (website, Auris, Shiksha, Careers360) gave the partner token access to 6 REST classes and 6 objects.
- *Fix:* the Partner Integration User moved to a new profile, `Partner API Only Integration`.
  - It has the Salesforce Integration licence, API Enabled and API Only User.
  - It has no object access.
  - It explicitly disables the 5 MCube/dialer classes that Salesforce grants to every new profile.
- *Verified in au-uat:*
  - The user's only class access is `MBARendezvousLeadWebhook`.
  - `/saveLead/` and `/LeadConversion` return 403.
  - Lead is not queryable through the standard API.
  - The lead API returns 200.
- *Production:* deploy the same profile file, then set the new user's profile to it.
- *Future partners:* add a permission set only; never add access to this profile.
- *Code review:* also found a rare batch case. Two copies of one student in the same list, both matching one existing lead, make the whole list return 500 ("Duplicate id in list"). Jitendra decided to leave it as is, because it is minor and the partner guide says not to send the same student twice in one list.

## Risk / effort

- Risk: 🟡 Medium. The change is a Production config-only addition, it does not touch existing partners' mappings, and it creates a new external credential.
- Effort: 🕐 Quick (under 1 hour of build) plus test-lead coordination with MBA Rendezvous.
- Stakeholders: Amit Mehta and Priti Kumari (AMSoM admissions), who should know the new Lead Source value for reports.

## Generic Partner Lead API (Jitendra V approved, 2026-11-18)

**Goal:** one API for MBA Rendezvous and all future partners. Every partner uses the same JSON format, and everything specific to a partner or department is configuration.

| Decision | Detail |
|---|---|
| Endpoint | `POST /services/apexrest/partner/lead` (`PartnerLeadWebhook` and `PartnerLeadService`). It replaces `/partner/mbarendezvous/lead`. |
| Required keys | `leadSource`, `department`, `firstName`, `email`, `phone` |
| Partner check | `leadSource` must match an active `Partner_Lead_Source__mdt` record whose `OAuth_App_Name__c` is the app that issued the token, read from `LoginHistory.Application` of the session. A partner cannot send another partner's source; the error lists only the caller's own sources. |
| Department | Must be a `Department_Record_Type_Mapping__mdt` department (Masters, Undergraduation, Phd, Executive Education, CLeF, Graduation, matched case-insensitively). It sets the record type and `Department__c`. A new department needs one new record and no code. |
| Programme | Optional; any active `Preferred_Programme__c` value. If none is sent, the partner's `Default_Programme__c` is used only for `Default_Programme_Department__c` (MBA Rendezvous: MBA for Masters); otherwise it stays blank. A non-Masters lead without a programme gets no owner (accepted). |
| Field mapping | 10 `WebFormFieldMapping__mdt` records with TypeOfForm `Partner_API` and no department, shared by every partner. |
| Duplicates | Matched within the same department: email, phone and admission year, plus programme if one is sent. |
| New partner onboarding | Create an External Client App on the shared Partner Integration User, add a `Partner_Lead_Source__mdt` record, and add the Lead Source picklist value. No code. |

au-uat deploy `0Afft000000RV69CAG` passed 33 of 33 tests. The live test passed.

**Pending:**
- MBA Rendezvous moves to the new URL and keys.
- Remove the old MBA-specific API (YES-DELETE): the 4 classes, the 10 + 1 `*_MBA_Rendezvous` mappings, the old flag and the old permission set.
- Update the partner guide and the Postman files.
- Production rollout.
