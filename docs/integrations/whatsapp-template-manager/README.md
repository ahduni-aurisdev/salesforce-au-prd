# WhatsApp Template Manager

Internal tool on a Salesforce **public Site** for creating and reviewing WhatsApp message templates on Meta,
following WhatsApp Manager's "Create template" flow. Approved templates are then used from Salesforce
Marketing Cloud. Sending and deleting are out of scope.

Everything lives in Salesforce: UI (Visualforce), API (Apex REST), configuration (custom metadata,
custom setting), secret (External Credential) and logs (custom objects).

Requirements and decisions: [docs/requirements/req_whatsapp-template-manager.md](../../requirements/req_whatsapp-template-manager.md)

---

## 1. How it works

```
Browser (Site, no login)
  └─ WaTemplateManager.page  ── fetch, same domain, header X-Admin-Key ──►  /services/apexrest/wa-template-api
                                                                                 │  WaTemplateApi (routing, response shape)
                                                                                 │  WaAuthService (feature flag + access key)
                                                                                 │  WaTemplateService (accounts, list, create, upload)
                                                                                 │  WaTemplateValidator (Meta's template rules)
                                                                                 │  WaGraphClient ── callout:Meta_Graph ──► graph.facebook.com/{version}/…
                                                                                 │       Authorization: Bearer|OAuth {!$Credential.Meta_WhatsApp.token}
                                                                                 └─ WA_Template_Log__c (creates), API_Log__c (failures, via ZoomLogger)
```

| Piece | API name | Notes |
|---|---|---|
| Page (Site home) | `WaTemplateManager` | Self-contained: no CDN, no external fonts. Light and dark mode. |
| REST class | `WaTemplateApi` | `urlMapping = /wa-template-api` |
| Named Credential | `Meta_Graph` | `https://graph.facebook.com`, formulas in headers **on**, generate auth header **off** |
| External Credential | `Meta_WhatsApp` | Custom protocol, principal `Default`, parameter `token` (entered in Setup only) |
| Settings | `WA_Setting__mdt.Default` | `App_Id__c`, `Graph_Version__c` (v27.0) |
| Accounts | `WA_Account__mdt` | One record per WABA: `WABA_Id__c`, `Display_Label__c`, `Active__c`, `Sort_Order__c` |
| Access keys | `WA_Access_Key__c` (list custom setting, Public: Protected is not allowed in production) | One row per person/team: `Name` (shown in the log), `Key`, `Active`, `All Numbers`, `WABA IDs` (comma-separated). Replaced `WA_Admin_Key__c` on 2026-12-03. |
| Kill switch | `FeatureFlag.WA_Template_Manager` | Deployed **off**. Off = every API call returns 503. |
| Audit log | `WA_Template_Log__c` | One row per successful create. `CreatedDate` = timestamp. |
| Failure log | `API_Log__c` | `Log_Name__c = WaTemplateManager`. Never contains the token or request bodies. |
| Guest access | Permission set `WA_TEMPLATE_MANAGER_GUEST` | Class `WaTemplateApi`, page, principal `Meta_WhatsApp-Default`, log Read/Create |
| Admin access | Permission set `WA_TEMPLATE_MANAGER_ADMIN` | Read-only access to `WA_Template_Log__c` for internal users |
| Site | `WA_Template_Manager` | Path prefix `watemplates`, home page `WaTemplateManager` |

---

## 2. Setup, in order

Do these in **au-uat** first. Steps marked *(deploy)* are done by the deployment; the rest are manual.

1. *(deploy)* Deploy the components listed above. The Site is created active, and the feature flag is deployed off.
2. **Check the Site.** Setup → Sites → **WA Template Manager**:
   - Site URL is `https://<your-domain>.my.salesforce-sites.com/watemplates` (sandbox: `…--hlisuat.sandbox.my.salesforce-sites.com/watemplates`).
   - Active home page = `WaTemplateManager`.
   - Clickjack protection = *Allow framing by the same origin only* (set by the deploy).
3. **Guest user access.** On the Site page, click **Public Access Settings** → **View Users** → open the guest user
   (*WA Template Manager Site Guest User*) → **Permission Set Assignments** → **Edit Assignments** → add
   **WA Template Manager Guest** → Save.
   (Nothing else is needed on the guest profile. Leave it with no object access.)
4. **Enter the Meta token.** Setup → Named Credentials → **External Credentials** tab → **Meta WhatsApp**:
   - Under **Principals**, edit **Default** → **Authentication Parameters** → **Add**:
     Name `token`, Value = the system user's token → Save.
   - The token is stored encrypted by Salesforce. It is never in the repo or in any metadata file.
   - **Do not** add custom headers on the External Credential. Apex sets the `Authorization` header per call
     (`Bearer` for normal calls, `OAuth` for the upload data step, as Meta requires).
5. **Check the Named Credential.** Setup → Named Credentials → **Meta Graph**: URL `https://graph.facebook.com`,
   External Credential `Meta WhatsApp`, **Generate Authorization Header** off, **Allow Formulas in HTTP Header** on.
6. **App ID.** Setup → Custom Metadata Types → **WA Setting** → Manage Records → **Default** → Edit:
   - `App ID` = your Meta app ID (needed for media header uploads). Find it under developers.facebook.com → your app → App settings → Basic.
   - `Graph Version` = `v27.0`.
7. **Add the WhatsApp accounts.** Custom Metadata Types → **WA Account** → Manage Records → **New**, once per WABA:
   - Label / Name: e.g. `AU_Admissions`
   - `WABA ID`: the **Messaging account (WABA) ID**, not the phone number ID
   - `Display Label`: `Name (+91 XXXXX XXXXX)`, e.g. `AU Admissions (+91 98765 43210)`. The page splits this into name and number.
   - `Active`: ticked · `Sort Order`: 1, 2, 3…
8. **Create access keys.** Setup → Custom Settings → **WA Access Key** → **Manage** → **New**, once per person or team:
   - `Name`: who the key is for, e.g. `Admissions_Team` (max 38 characters; shown in WA Template Log)
   - `Key`: a long random value (16+ characters), different on every row. Give it only to the people in this row.
   - `Active`: ticked
   - `All Numbers`: tick for a key that sees every active number (including numbers added later), e.g. your own admin key
   - `WABA IDs`: otherwise, the WABA IDs this key can use, separated by commas (copy them from WA Account)
9. **Give admins the log.** Assign **WA Template Manager Admin** to anyone who should see `WA Template Log` records.
10. **Switch on.** Custom Metadata Types → **Feature Flag** → **WA Template Manager** → `IsEnabled` = ticked.
11. Open the Site URL, sign in with the key, choose a number and run the UI tests in section 5.

---

## 3. Day-to-day operations (all config, no code)

| Task | How |
|---|---|
| **Add a number** | New `WA Account` record (step 7). Assign the Meta system user to that Messaging account with Full control first. |
| **Hide a number** | Untick `Active` on its `WA Account` record. It disappears from the switcher and the API refuses its WABA ID (403). |
| **Rotate the token** | External Credential **Meta WhatsApp** → principal **Default** → edit parameter `token` → paste the new token. Takes effect on the next call. |
| **Give someone access** | Custom Settings → **WA Access Key** → Manage → **New** row (step 8) with their numbers. |
| **Change what a key sees** | Edit the row's `WABA IDs` or `All Numbers`. Takes effect on their next action (they may need to refresh to update the number list). |
| **Block a key** | Untick `Active` on its row (or delete the row). The person is signed out on their next action. |
| **Change a key** | Edit the row's `Key`. Everyone using the old value is signed out on their next action. |
| **Upgrade the Graph version** | `WA Setting` → Default → `Graph Version` (format `vNN.N`). Check Meta's changelog for breaking changes to `message_templates` first. |
| **Switch the tool off** | Feature Flag **WA Template Manager** → untick `IsEnabled`. The page then shows "switched off" after sign-in. Or deactivate the Site. |
| **See what was created** | `WA Template Log` list view **All** (needs the admin permission set), or a report on WA Template Logs. |
| **Investigate failures** | `API_Log__c` where `Log Name = WaTemplateManager`: Meta error code/subcode and the operation. |

---

## 4. API reference

Base URL: `https://<site-domain>/watemplates/services/apexrest/wa-template-api`

Every call needs the header `X-Admin-Key: <access key>` (any case; the header name is kept from version 1). `wabas` returns only the key's numbers; `list` and `create` on a number outside the key return 403. Every response is JSON:
`{"ok":true, …}` or `{"ok":false,"error":"<human-readable message>"}`.

| Call | Body | Success response |
|---|---|---|
| `GET ?action=wabas` | none | `{"ok":true,"accounts":[{"wabaId":"…","label":"Name (+91 …)"}]}` |
| `GET ?action=list&wabaId=…` | none | `{"ok":true,"templates":[{id,name,status,category,language,components,rejected_reason,quality_score}],"count":n,"truncated":false}` |
| `POST ?action=create&wabaId=…` | Meta template JSON (`name`, `language`, `category`, `components`) | `{"ok":true,"id":"…","name":"…","language":"…","status":"PENDING","category":"MARKETING"}` |
| `POST ?action=upload&fileName=…&fileType=…` | raw file bytes, `Content-Type: application/octet-stream` | `{"ok":true,"header_handle":"4::…"}` |

| HTTP | Meaning |
|---|---|
| 400 | Invalid input (template rules, bad WABA ID format, unknown action), or Meta rejected the request (Meta's `error_user_msg`, fallback `message`) |
| 401 | Missing, wrong or inactive access key |
| 403 | Number not allowed for this access key |
| 403 | WABA ID is not an Active `WA Account` |
| 405 | Wrong method for the action |
| 413 / 415 | Upload over 4 MB / unsupported file type |
| 503 | Meta rate limit or Meta timeout (message says which) |
| 500 | Meta, token or callout problem (message says which). Apex REST cannot return 429/502/504; Salesforce would replace the body with a bare 500 |
| 503 | Tool switched off, no access keys set up, the same key on two rows, or settings missing |

Listing follows `paging.cursors.after` and builds each next URL through the Named Credential. It never follows
`paging.next`, which contains the token. It stops at 10 pages of 100 templates (1,000), at half the heap, or when the
callout time budget (110 s of the 120 s limit) runs low, and then returns `truncated: true`.

---

## 5. Test plan

### 5.1 Postman: Site REST endpoint (au-uat)

Create a Postman environment with `site` = `https://<sandbox-site-domain>/watemplates`, `key` = an access key with All Numbers, `waba` = a configured WABA ID.

| # | Request | Expected |
|---|---|---|
| P1 | `GET {{site}}/services/apexrest/wa-template-api?action=wabas` with `X-Admin-Key: {{key}}` | 200, active accounts only, in Sort Order |
| P2 | Same, header name in lowercase `x-admin-key` | 200 |
| P3 | Same, no header | 401 "Enter your access key to continue." |
| P4 | Same, wrong key | 401 "The access key is incorrect or no longer active…" |
| P4a | `wabas` with a key limited to one number | 200, only that number |
| P4b | `list` with that limited key and a WABA ID it doesn't have | 403 "This access key cannot use this WhatsApp number…" |
| P5 | Feature flag off, any call | 503 "…switched off…" |
| P6 | `GET …?action=list&wabaId={{waba}}` | 200, same templates as Postman call 3 of the Meta collection (all statuses) |
| P7 | `GET …?action=list&wabaId=123456789` (not configured) | 403 |
| P8 | `GET …?action=list&wabaId=abc` | 400 "Choose a WhatsApp number first." |
| P9 | `POST …?action=create&wabaId={{waba}}`, body = Meta collection call 4's body with a new name | 200, `status` PENDING (or APPROVED); row in `WA Template Log` |
| P10 | Same body again (same name and language) | 400 with Meta's duplicate message |
| P11 | Create with `"name":"Bad Name"` and body `"{{1}} hi"` without samples | 400 listing every problem; no Meta call (check `API_Log__c` stays empty) |
| P12 | `POST …?action=upload&fileName=banner.png&fileType=image/png`, body binary (a PNG < 4 MB), `Content-Type: application/octet-stream` | 200 with `header_handle` |
| P13 | Upload a 5 MB file | 413 |
| P14 | Upload `fileType=image/gif` | 415 |
| P15 | `GET …?action=create` | 405 |
| P16 | `GET …?action=delete` | 400 (delete is not part of this API) |
| P17 | Clear the `token` parameter in the External Credential, call P6 | 500 "Meta rejected the access token…" (or "Salesforce could not read the Meta token…"). Restore the token afterwards. |

### 5.2 UI test cases

| # | Steps | Expected |
|---|---|---|
| U1 | Open the Site URL | Sign-in screen. The key field has a show/hide button. |
| U2 | Sign in with a wrong key | Error popup "The access key is incorrect or no longer active…"; field cleared and focused |
| U3 | Sign in with the right key | App opens. **No number selected**; "Choose a WhatsApp number" prompt; tabs disabled |
| U4 | Open the switcher with the keyboard (Tab, Enter/↓, ↑/↓, Enter, Esc) | Works fully; tick on the active number; title shows name and number |
| U5 | Choose a number | List loads with a skeleton, then rows; "Updated hh:mm"; counts on the filter chips |
| U6 | Filter Approved / Pending / Rejected; type in search | List and counts behave; Paused/Disabled chip only appears if any exist |
| U7 | Click a row | Expands: WhatsApp preview (with the stored sample media for media headers), ID, language, category, status, rejection reason, quality; Copy name works |
| U8 | Duplicate as new | Create tab opens with the content copied and name `<name>_copy`; for media headers a toast asks to upload again |
| U9 | Type `Admission Open 2027!` as the name | Becomes `admission_open_2027` while typing |
| U10 | Body: click Add variable twice | `{{1}}`, `{{2}}` inserted at the cursor; two sample fields appear; preview shows samples; "Show placeholders" shows `{{n}}` |
| U11 | Body `{{1}} hello {{3}}` → Review | Errors for the gap and for starting/ending with a variable; ratio warning shown |
| U12 | B / I / S / Mono buttons on selected text | Markers wrap the selection; preview shows bold/italic/strike/mono |
| U13 | Header Image: drag a 5 MB JPG | Rejected client-side with a clear message; nothing uploaded |
| U14 | Header Image: drop a small PNG | Progress bar, then "Uploaded to Meta"; real image in the preview; Remove clears it |
| U15 | Buttons: add 3 quick replies + 1 website + 1 phone | Quick replies stay grouped; preview shows 2 buttons + "See all options" |
| U16 | Utility category | "Copy offer code" option disabled; an existing copy-code button is removed |
| U17 | Authentication category | Fixed OTP message, security recommendation and expiry options, Copy code / One-tap (package name + 11-char hash) |
| U18 | Review and submit a valid template | Summary + preview dialog; Submit shows a spinner; toast with Meta status; list opens filtered to the returned status (Pending normally), name searched |
| U19 | Submit a duplicate name/language | Dialog shows Meta's message; nothing logged in `WA Template Log` |
| U20 | Untick `Active` on your key row while signed in, then click Refresh | Signed out with "The access key is incorrect or no longer active…" |
| U20a | Sign in with a key limited to one number | Number picker shows only that number; created template's log row shows the key's Name in `Access Key` |
| U21 | Log out | Back to sign-in; key removed from sessionStorage; a new tab needs the key again |
| U22 | Dark mode (OS setting) and the preview's sun/moon toggle | App follows the OS; preview switches WhatsApp light/dark palette |
| U23 | Phone width (Salesforce mobile browser or devtools 390 px) | Single column, no horizontal scroll |

---

## 6. Limits and gotchas

- **User External Credentials object access.** Besides External Credential principal access, the guest user needs
  **Read** on the `User External Credentials` object (granted in `WA_TEMPLATE_MANAGER_GUEST`). Without it every Meta
  call fails with "You don't have read permissions on the User External Credential object" (shown as 500
  "Salesforce could not read the Meta token…").
- **Allowed HTTP statuses.** Apex REST only returns 200, 201, 202, 204, 206, 300-304, 400-417, 500 and 503. Any other
  status (429, 502, 504) makes Salesforce drop the JSON body and send a bare 500, so the tool uses 500 and 503 only.
- **Messaging account assignment.** The Meta system user must be assigned to each **Messaging account (WABA)** with
  Full control. Assigning only the phone number's "WhatsApp account" is not enough: templates live on the WABA.
  Symptom: 500 "Meta denied access to this WhatsApp account…" (Meta error 10/200).
- **4 MB upload cap.** Apex heap (6 MB) and callout size limits. Meta's own limits are higher (image 5 MB, video 16 MB, PDF 100 MB),
  but Meta uses the sample only for review. Compress larger samples.
- **30-day name reuse.** A deleted approved template's name can't be reused for 30 days. Same name in another language is allowed.
- **Rate limit.** Meta allows **100 template creations per Messaging account per hour** (shown as 503 here).
  Template count limit: 250 per Messaging account for unverified portfolios, up to 6,000 once verified.
- **Re-categorisation.** Meta may change the category (for example Utility → Marketing) during review. The toast and
  `WA Template Log.Category` show what Meta returned.
- **Variable ratio.** Meta rejects bodies with "too many variables relative to the message length" but does not publish
  the ratio. The page warns when there are fewer than 3 words of fixed text per variable. This threshold is a heuristic, not Meta's rule.
- **Graph version.** `v27.0` is what was tested in Postman. Meta's versions page listed v26.0 as newest when this was built.
  Upgrade through `WA Setting` only.
- **Preview of existing media templates.** Uses the sample URL Meta stores in `example.header_handle`
  (`scontent.whatsapp.net`). These URLs expire after a while; an expired one shows a grey placeholder.
- **No lockout.** By decision, there is no brute-force throttling. The key is the only protection: keep it long,
  rotate it, and switch the feature flag off when the tool isn't in use.
- **Access key visibility.** Keys are stored as plain text in a custom setting (by decision). Admins with access to
  Setup → Custom Settings can read it. "Protected" visibility only hides values inside managed packages.
- **Upload content type.** The page sends files as `application/octet-stream` with the real type in `fileType`,
  because Apex REST only reads raw bodies for content types it supports.

---

## 7. Guest-user notes and fallbacks

| Topic | Status | Fallback if blocked in the org |
|---|---|---|
| **External Credential principal access for the guest user** | Granted through `WA_TEMPLATE_MANAGER_GUEST` (`externalCredentialPrincipalAccesses: Meta_WhatsApp-Default`). Verify with Postman P6 after setup step 3. | Use a **legacy Named Credential** (Authentication protocol *Password*, user = any, password = token, "Allow merge fields in HTTP header" on, header formula `{!$Credential.Password}`). Legacy Named Credentials don't use principal access, so the guest user can call them. They are deprecated but still supported. Only `WaGraphClient` (two header constants and the credential name) would change. The token still lives only in Setup. |
| **Apex REST on a Site** | Works for guest users with class access (same pattern as the existing MBA Rendezvous and UG PreReg Sites). | — |
| **Guest-created log records** | `WA_Template_Log__c` records are owned by the Site's default record owner (`salesforce.admin`). Guest has Read/Create only and sees only what it creates in the request. | — |
| **Custom setting read by guest** | Apex reads `WA_Access_Key__c.getAll()` in system context; guest needs no permission. | — |
| **Raw upload body size on Sites** | Expected to work up to the 4 MB cap; confirm with Postman P12 using a ~3.9 MB file. | If the Site rejects large bodies, lower `MAX_UPLOAD_BYTES` in `WaTemplateService` and the matching `LIMITS.upload` in the page. |

---

## 8. Future work (out of scope now)

Carousel templates · limited-time offer · catalog / multi-product · Flows templates · GIF headers (Marketing Messages API only) ·
named parameters (`{{first_name}}`) · editing approved/rejected templates · deleting templates from the tool ·
template analytics · resumable uploads above 4 MB (chunked through `file_offset`).

---

## 9. Code and tests

| Class | Purpose | Coverage (au-uat validation 2026-11-26) |
|---|---|---|
| `WaTemplateApi` | REST routing, response shape, logging | 90.4% |
| `WaAuthService` | Feature flag, access keys and their numbers | 100% |
| `WaTemplateService` | Accounts, list/paging, create, upload | 100% |
| `WaTemplateValidator` | Meta template rules | 99.4% |
| `WaGraphClient` | Callouts, error mapping, time budget | 97.9% |
| `WaConfigSelector` | CMDT / custom setting reads with test overrides | 100% |
| `WaTemplateModels`, `WaException` | Typed responses, error type | 100% |
| **Total** | 46 tests in 6 test classes | **98.8%** |

Test classes: `WaTemplateApiTest`, `WaTemplateServiceTest`, `WaTemplateValidatorTest`, `WaGraphClientTest`,
`WaAuthServiceTest`, `WaConfigSelectorTest`. Helpers: `WaGraphMock` (HttpCalloutMock that records requests), `WaTestSupport`.
