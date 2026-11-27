# Programme-wise Marketing Attribution Report — au-prod

| Field | Value |
|---|---|
| Source | Jitendra Varma (chat), 2026-11-18. Reference sheet pasted by the user ("October 2025 – June 17, 2026", AURIS application count and leads by programme). The sheet is a layout reference only |
| Org | `au-prod` (salesforce.admin@ahduni.edu.in, Production). Data checked read-only on 2026-11-18 |
| Builds on | Dashboard "Communication – Marketing Attribution AdmY2027" (`01Zfv000001cEkXEAU`), see [req_report-dashboard-restructure.md](req_report-dashboard-restructure.md#protected-items) |
| Status | ✅ Deployed to au-prod 2026-11-18 (`0Affv0000013VrVCAU`). Data checks passed. ⏸ Waiting for user validation and the AURIS count check |
| Risk | 🟢 Low. One new formula field (stores no data, no automation), 2 new reports, 3 new dashboard components |

## As deployed (2026-11-18)

| Item | Detail |
|---|---|
| Field | `Lead.Marketing_Channel__c` (Text formula). Read access for the Admin profile only |
| Report | "Applications by Programme & Channel" (`00Ofv00000YELyfEAH`, API `AURIS_Applications_by_Programme_Channel`). Name shortened because report names are limited to 40 characters |
| Report | "Leads by Programme & Channel" (`00Ofv00000YELygEAH`) |
| Dashboard | 3 stacked bar charts added at rows 39 and 47: Applications by Programme & Channel, Applications by Programme & Stage, Leads by Programme & Channel. Dashboard tables cannot show a cross-tab, so the programme × channel tables are the reports themselves. Lightning stacked charts show values on hover only |
| Checked | The formula matches the rules on all 6,451 AY2027 Masters leads. Applications report: 60 (43 Initiated = 1 META + 42 OW; 17 Submitted = 17 OW). Leads report: 6,451 |
| Leads report note | Lead Source values that exist on records but are not in the picklist (for example "Meta Ads", 1 lead) fall under Other in the leads report. The `Marketing_Channel__c` field handles them correctly |
| Added 2026-11-19 | Report "Leads by Programme & Marketing Channel" (`00Ofv00000YGJBBEA5`, columns META / LinkedIn / Google Ads / PW / OW) and a matching dashboard chart, so PW / OW show for leads. All 3 reports show the lead list (detail rows). Clicking a bar on the 4 programme charts opens the report filtered to that segment. Deploy `0Affv0000013iVNCAY` |
| Changed 2026-11-19 (part 3) | Programme grouping shows every programme on Masters leads: 8 short names (MBA … MS HDS) and 12 Exec Ed programmes under their full names, with blank shown as "Not specified". Salesforce allows max 20 bucket groups; UG/PhD values on a Masters lead would fall under "Not specified". "Leads by Programme & Channel" now splits each column into PW / OW. Deploy `0Affv0000013iiHCAQ` |
| PW on application charts | Hidden while no AY2027 application has a campaign (PW = 0). Salesforce leaves out empty channels; PW appears automatically with the first PW applicant |
| Effort | 🕒 Medium (1–4 hr) |

## Confirmed decisions (2026-11-18)

| # | Question | Answer |
|---|---|---|
| 1 | Admission year | The sheet is a layout reference only. The report follows the dashboard: **Admission Year - 2027** |
| 2 | PW (paid) | `Campaign_Name__c` is not blank |
| 3 | OW (organic) | Every lead that is not PW |
| 4 | Application stages | **Application Initiated** and **Application Submitted** only. Registered is not configured in Salesforce yet |
| 5 | Google Form / Meta | Skip Google Form. Meta = `LeadSource` Meta Ads (`Meta_Ads` / `Meta Ads`). No Lead Gen / Events split |
| 6 | Bottom table of the sheet | Skipped |
| 7 | Where | On the same dashboard, "Communication – Marketing Attribution AdmY2027" |
| 8 | Must match AURIS | Yes. A count check against an AURIS export is part of validation |

## Data findings that affect the design (AY2027, Masters record type)

- **AURIS no longer overwrites the lead source.** Since 1 Sep 2026 (`saveWebTo_YourProfileData`, `saveWebsiteLead`) the original `LeadSource` is kept and "AURIS" is never set. Only 16 AY2027 Masters leads still say AURIS, so channel attribution of applications works for AY2027. It did not work for AY2026.
- **Website forms fill `Campaign_Name__c` with the text "Website"** (392 of 394 brochure leads, 73 of 78 query leads, all Connect leads). Under the plain rule "campaign not blank = PW", every organic website lead would count as paid. ⚠️ Proposed: treat `Website` as no campaign.
- **Every Meta lead has a campaign name** (1,918 of 1,918, e.g. `MBA2027_LeadGen_1Sep26`). The channels must not overlap, so Meta, LinkedIn and Google Ads are checked first and PW / OW apply to the rest. Otherwise the META column would always be 0.
- **336 leads have no `LeadSource` but a Meta lead-gen campaign** (`MTech_Composites2027_LeadGen_23Sep26`). By the rules above they count as PW. This is a data issue on those leads, flagged only.
- AY2027 applications so far: 60 (43 Initiated, 17 Submitted, across 8 programmes). Expected split: 1 META, 59 OW, 0 PW.
- ⚠️ 22 of the 60 applications have no `LeadSource` and no campaign, and 10 still have `LeadSource = AURIS`. All count as OW. Flagged only.

## Design

### 1. New Lead formula field: `Marketing_Channel__c` (Text, label "Marketing Channel")

A report bucket can use only one field. The channel needs both `LeadSource` and `Campaign_Name__c`, so it needs a formula field. Each lead gets exactly one channel, checked in this order:

| Order | Channel | Rule |
|---|---|---|
| 1 | META | `LeadSource` = `Meta_Ads` or `Meta Ads` |
| 2 | LinkedIn | `LeadSource` = `LinkedIn Ads` or `Linkdin Ads` |
| 3 | Google Ads | `LeadSource` = `Google_ads` or `Google Ads` |
| 4 | PW | `Campaign_Name__c` not blank and not `Website` |
| 5 | OW | everything else |

The "+ OW" columns of the sheet (PW + OW, META + OW, L + OW) are dropped, because OW is now "everything that is not PW" and one lead has one channel.

FLS: read-only for System Administrator and the users who run Communication reports.

### 2. New reports, folder "Communication – Marketing Attribution", Lead report type `Leads_Communication__c`

Both use the filters Record Type = Masters and Admission Year = Admission Year - 2027, and a **Programme** bucket on `Preferred_Programme__c`:
MBA · MS Economics · MS QF · MMS HM · MTech CSE · MTech VLSI (both VLSI values) · MTech Composites · MS HDS.

| Report | Format | Rows | Columns | Extra filter |
|---|---|---|---|---|
| Applications by Programme & Channel (API `AURIS_Applications_by_Programme_Channel`) | Matrix | Programme | Status (Initiated / Submitted) → Marketing Channel | Status = Application Initiated, Application Submitted |
| Leads by Programme & Channel | Matrix | Programme | Lead Channel bucket on `LeadSource`: Website – Brochures, Website – Queries, Website – Connect, Meta, Google Ads, LinkedIn, Other | – |

Row and column totals are on, which gives the sheet's "Total", "Initiated", "Submitted" and "Grand Total" columns.

### 3. Dashboard "Communication – Marketing Attribution AdmY2027"

Two table components are added below the existing 10. Nothing existing changes. The dashboard's Department / Lead Source filters also apply to the new components.

## Build and deploy steps

1. Retrieve the current dashboard from `au-prod` (backup), and build the field, the 2 reports and the dashboard change locally.
2. Deploy the field + FLS to `au-uat` and check the formula against sample leads.
3. Run a dry run (`--dry-run`) on `au-prod`, then show the confirmation block, then wait for `YES`.
4. Deploy, then check the numbers against SOQL counts per programme / channel.
5. **AURIS match check:** the user provides the AURIS AY2027 count by programme and stage, and the two are compared. Any gap is investigated (missing `Preferred_Programme__c`, wrong admission year or record type).
6. Update `docs/changelog.md`.

## Rollback

- Dashboard: redeploy the backed-up version, which removes the 2 components.
- Reports: they can be left in place, or deleted with `YES-DELETE`.
- Field: it stores no data, so removing it loses nothing. Removing it is still a delete and needs `YES-DELETE`, after the reports that use it are removed.

## Not in scope (later)

- Registered stage: once AURIS sends it, add it to the status grouping.
- "Analysis" block of the sheet (Total / %): not defined yet.
- Fix the 336 Composites lead-gen leads with blank `LeadSource`.

## Stakeholder impact

Communication team: two new tables on their dashboard. No existing component changes.
