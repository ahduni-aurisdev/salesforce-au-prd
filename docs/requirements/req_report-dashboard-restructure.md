# Report & Dashboard Restructure — au-prod

| Field | Value |
|---|---|
| Source | Requests from Jitendra Varma (chat), 2026-11-12 and 2026-11-13 |
| Org | `au-prod` (salesforce.admin@ahduni.edu.in, Production) |
| Status | ✅ Plan approved 2026-11-13. **On hold until the user says to implement.** Nothing deployed. Each phase still needs its own dry run and `YES`. |
| Visual layout | [AU Analytics Folder Plan](https://claude.ai/artifact/N9yStsFFCSPJxWLYHK8TSC): every report and dashboard in its planned folder (private artifact) |
| Risk | 🟡 Medium. No deletes; 2026 figures stop showing in 53 reports; archived items become admin-only. |
| Effort | 🕒 Medium (1–4 hr) |
| Inventory | [req_report-dashboard-restructure_inventory.csv](req_report-dashboard-restructure_inventory.csv): every report and dashboard with its decision |
| Backups | `backup/analytics_2026-11-12/`: full retrieve of reports, dashboards and folders incl. sharing<br>`backup/admission-year-filter_2026-11-13/before/`: the 53 reports as they are today<br>`backup/admission-year-filter_2026-11-13/after/`: the same 53 reports with the filter changed |

## Confirmed decisions

| Date | Decision |
|---|---|
| 2026-11-12 | Folders organised **by business unit**. |
| 2026-11-12 | Archive rule: **not run in the last 6 months**. |
| 2026-11-12 | **No deletion.** Archive only. Empty folders are renamed into the archive group. |
| 2026-11-12 | **Users unchanged.** No change to dashboard running users, owners or folder sharing. |
| 2026-11-13 | Reports filtered on **Admission Year 2026 or earlier are changed to 2027**. This replaces the earlier idea of separate admission-year folders. |
| 2026-11-13 | **Report folders use main folders with subfolders.** Folders whose sharing would give access to another team, or a higher access level, stay as separate top-level folders. |
| 2026-11-18 | **Always keep** the dashboard "Communication – Marketing Attribution AdmY2027" and its 5 source reports. They are never archived, even if the usage re-check before implementation would mark them unused. See [Protected items](#protected-items). |

## Protected items

These are kept in every phase, whatever the 180-day usage check says. Details from `backup/analytics_2026-11-12/`.

**Dashboard**

| Field | Value |
|---|---|
| Name | Communication – Marketing Attribution AdmY2027 |
| Id | `01Zfv000001cEkXEAU` |
| API name | `Commincation/RojssFnqySVAknyMANSWNSyDyVpraL` |
| Folder | Commincation (shared to salesforce.admin, Manage) |
| Running user | salesforce.admin@ahduni.edu.in (specified user) |
| Filters | Department, Lead Source |
| Components | 10 (4 metrics, 2 stacked bar, donut, line, bar, funnel) |
| Last admin view | 2026-11-06 |

**Source reports** (folder "Communication – Marketing Attribution", API folder `CommunicationMarketingAttribution`, shared to salesforce.admin, Manage). All already filter on **Admission Year - 2027**, so phase 1 does not change them.

| Report | Id | API name | Report type | Format | Admission Year filter | Dashboard components |
|---|---|---|---|---|---|---|
| Leads by Department & Lead Source | `00Ofv00000XeY6PEAV` | `Leads_by_Department_Lead_Souce_Ahb` | Leads_Communication__c | Summary | Lead, 2027 | Total Leads · Leads by Department & Source · Leads Share by Department · Top Lead Sources |
| Lead Trend by Department | `00Ofv00000Xea1lEAB` | `Lead_Trend_by_Department_xjs` | Leads_Communication__c | Matrix | Lead, 2027 | Weekly Lead Trend |
| Leads by UTM | `00Ofv00000XeqHpEAJ` | `Leads_by_UTM_pjC` | Leads_Communication__c | Summary | Lead, 2027; UTM Source not blank | Leads with UTM |
| Opportunities by Department & Stage | `00Ofv00000Xh5CjEAJ` | `Opportunities_by_Department_Stage_Cks` | Leads_with_Applications__c | Summary | Opportunity, 2027; has Opportunity | Total Opportunities · Opportunities by Department & Stage |
| Admissions by Original Lead Source | `00Ofv00000Xh6OvEAJ` | `Admissions_by_Original_Lead_Source_TNv` | Leads_with_Applications__c | Matrix | Opportunity, 2027 | Opportunities with Lead Source · Admissions by Original Lead Source |

In the folder plan the reports move to **07 Marketing Reports / Communication Attribution** and the dashboard folder is renamed **07 Marketing – Communication Dashboards**. The move keeps every Id, so the dashboard keeps working.

## Current state (2026-11-12)

- 511 reports, 54 dashboards, 92 folders (67 report / 25 dashboard); 40 folders are empty.
- "Archive Report" holds 209 reports, but 46 are still in use. "Archive Dashboard" holds 15 dashboards, and 10 of them are still in use.
- 97 reports filter on admission year: 72× 2026, 16× 2027, 1× 2024, the rest multi-year or academic year.
- 36 report names are duplicated across 96 reports, and 345 reports have no description.
- 14 dashboards run as inactive users (left unchanged per decision).
- ⚠️ The PRM report and dashboard folders give **Manage** access to external integration users (Careers360, Shiksha, website and Auris integration users). Flagged only; not changed.

## Rules applied

| Item | Rule |
|---|---|
| Report | **KEEP** if run in the last 180 days (`LastRunDate`, org-wide) or if it feeds a dashboard that is kept. Otherwise **ARCHIVE**. |
| Dashboard | **KEEP** if any of its reports ran in the last 180 days or the admin viewed it in the last 180 days. Otherwise **ARCHIVE**. |
| Admission year | KEEP reports with an `Admission_Year__c` filter of 2026 or earlier → `Admission Year - 2027`. Archived reports keep their old filter. |
| Private folders | 15 reports and 2 dashboards in users' personal folders are **left untouched**. |

Limits:
- Event Monitoring is not enabled, so org-wide dashboard view counts are not available.
- Opening a dashboard does not update its reports' `LastRunDate`.
- Scheduled subscriptions run the report, so subscribed reports count as recently run and are kept.

## Phases

| # | Phase | Items | Method | Status |
|---|---|---|---|---|
| 0 | Backup | All reports, dashboards and folders | `sf project retrieve` | ✅ Done |
| 1 | Admission Year filter → 2027 | 53 reports | Metadata deploy of the edited `.report` files (same API name, so same Id) | ✅ Dry run passed, ⏸ awaiting `YES` |
| 2 | Test the ID-preserving move | 1 report + 1 dashboard in `au-uat`, moved and then moved back | Analytics REST API | ⏸ awaiting `YES-UAT` |
| 3 | Archive unused items | 85 reports + 10 dashboards into Archive | Analytics REST API (`PATCH /analytics/reports/{id}`, `/analytics/dashboards/{id}`); each move logged | ⏸ after phase 2 |
| 4 | Bring active items out of Archive | 46 reports + 10 dashboards into the new "09 Admin" folders | Analytics REST API | ⏸ after phase 2 |
| 5a | Create the new report folder tree (main folders + subfolders, separate folders, "09 Admin") | 6 main report folders with 19 subfolders, 6 separate report folders, 1 new admin report folder | Metadata deploy of new `ReportFolder` items; sharing set on the main folder only | ⏸ dry run + `YES` |
| 5b | Move kept reports into the new tree | ~200 reports | Analytics REST API (Id kept); each move logged | ⏸ after 5a |
| 5c | Rename the emptied old report folders "99 Archive – *old name*"; rename dashboard folders by unit; create "09 Admin – Active Dashboards" | Folder labels only | Metadata deploy with only `<name>` changed; sharing XML kept identical | ⏸ dry run + `YES` |
| 6 | Verify + changelog | All | Re-query `FolderName` and filters; open 5 key dashboards; `docs/changelog.md` | — |

### Phase 1 details: filter change

| Current filter value | Count | New value |
|---|---|---|
| `Admission Year - 2026` | 51 | `Admission Year - 2027` |
| `Admission Year - 2025, Admission Year - 2026` | 1 ("Leads Touched within last 7 days", Graduate) | `Admission Year - 2027` |
| `Admission Year - 2026, Admission Year - 2027` | 1 ("UG Lead Report - 2026 UP", UG) | `Admission Year - 2027` |

- The diff between `before/` and `after/` is only these 53 `<value>` lines.
- Dry-run deploy `0Affv0000012alBCAQ`: 53/53 components, 0 errors, 1/1 tests passed.
- **Not changed:**
  - 3 CDC reports filtered on `Academic_Year__c = 2026`
  - 16 reports already on 2027
  - 1 report filtered 2027–2030
  - archived reports
- **Open question:** 4 report names still say 2026 after the change. Should they be renamed?
  - UG Lead Report - 2026
  - UG Lead Report - 2026 UP
  - Undergraduation Opportunities - 2026
  - Total Leads Admission Year 2026
- **Dashboards that will show 2027 instead of 2026:**
  - PhD Lead Dashboard (×2)
  - MTech Lead Dashboard
  - Exec Ed Lead Dashboard
  - My Leads and Opportunties
  - Stakeholder: PhD / MTech / Executive Education Lead Dashboards
  - Undergrad Lead Dashboard and Undergraduation Lead Dashboard. These currently mix 2026 and 2027 and will then be all 2027.

### Phase 3 details: dashboards to archive

NPSP Development Analysis, NPSP Development Forecasting, NPSP Giving Range Analysis, MTech Opportunity Dashboard, PhD Opportunity Dashboard, User Logins & Activity, Finance for Non-Finance Professionals Programme Dashboard, PRM Channel Sales, PRM Channel Marketing, PRM Channel Management Overview.

The move list for the 85 reports is in `backup/admission-year-filter_2026-11-13/archive_moves.csv`.

### Report folder design: main folders with subfolders (phase 5, decided 2026-11-13)

Salesforce subfolders cannot be shared on their own; they use the sharing of the main folder above them. Each main folder is therefore shared with the combined sharing of the old folders under it.

**Rule (confirmed 2026-11-13):** old folders are grouped under a main folder only when the combined sharing does not give another team access or a higher access level. Folders that would cause that stay as separate top-level folders.

| Main folder | Subfolders | Main folder sharing (combined from old folders) | Access change |
|---|---|---|---|
| 01 Leadership Reports | CEO Reports | none (as today) | None |
| 02 UG Reports | Top Level · Director · Dashboard Source | swarnmani.singh (Manage), Director_of_UG (Edit) | 🟡 UG leadership: Swarnmani and Director of UG each also see the other's folders and the dashboard source reports |
| 03 Graduate Reports | Reports · AMSOM Dashboard Source · AMSOM Lead Activity · Masters · MTech Dashboard Source | masters.admissions, Associate_Director_Graduate_Admissions, Manager_of_Outreach (as on Graduate Reports today) | 🟡 Same team also sees the AMSOM, Masters and MTech folders |
| 04 PhD Reports | Reports · Dashboard Source · Dashboard Reports (Older) | none (as today) | None |
| 05 Exec Ed Reports | Lead · Opportunity · CLeF | none (as today) | None |
| 06 CDC Reports | Account · Campus Drive · Lead · Opportunity | All Internal Users, Manage (as today) | None |
| 07 Marketing Reports | Communication Attribution · Call Details (Mcube) | salesforce.admin (as today) | None |

**Kept as separate top-level folders**, each with exactly its current sharing:

| Separate folder | Was | Reason |
|---|---|---|
| 02 UG – Sales Team Reports | UG Reports - User Level | Sales roles have Edit; grouping would let them edit the dashboard source reports |
| 05 Exec Ed & CDC – Shared Reports | Executive Education & CDC Reports | Grouping would give the CDC Directors all Exec Ed reports |
| 05 Exec Ed & PhD – Lead Reports | Lead Reports | Grouping would give the Doctoral Deputy Manager Manage on all Exec Ed reports |
| 07 Marketing – WhatsApp Reports | WhatsApp Reports | All users have Manage; grouping would expose Attribution and Call Details to everyone |
| 07 Marketing – Lead Source History | Lead Source History | All users have View only; grouping with WhatsApp would give everyone Manage |
| 08 Channel Partners – KollegeApply | AayushShah | Single folder with its own sharing |

**How the moves work:** the Metadata API cannot move an existing folder under a new parent, because a new path creates a new folder. So the new tree is created, reports are moved into it with the REST API (Ids kept), and the emptied old folders are renamed "99 Archive – *old name*". No folder is deleted.

Grouping only ever adds access, never removes it, so no dashboard loses access to its source reports.

**Dashboard folders** are not nested. They are only renamed by unit, as shown below.

### Why moves use the REST API, not a metadata deploy (phases 3–4)

Deploying a report under a new folder path creates a **new** report with a new Id and leaves the original in place. Bookmarks, dashboards and subscriptions keep pointing at the old Id. The REST API move keeps the Id.

## After all phases: how it will look

### Report folders

The numbers in brackets are report count / reports whose filter changes to AY2027.

```
01 Leadership Reports
 └─ CEO Reports                               (5)
02 UG Reports
 ├─ Top Level                                 (19 / 1)
 ├─ Director                                  (7 / 5)
 └─ Dashboard Source                          (9 / 3)
02 UG – Sales Team Reports       [separate]   (5 / 3)
03 Graduate Reports
 ├─ Reports                                   (32 / 8)
 ├─ AMSOM Dashboard Source                    (21)
 ├─ AMSOM Lead Activity                       (2)
 ├─ Masters                                   (7)
 └─ MTech Dashboard Source                    (10 / 6)
04 PhD Reports
 ├─ Reports                                   (10 / 9)
 ├─ Dashboard Source                          (10 / 6)
 └─ Dashboard Reports (Older)                 (5 / 5)
05 Exec Ed Reports
 ├─ Lead                                      (5 / 4)
 ├─ Opportunity                               (12 / 1)
 └─ CLeF                                      (5)
05 Exec Ed & CDC – Shared Reports  [separate] (1)
05 Exec Ed & PhD – Lead Reports    [separate] (5 / 2)
06 CDC Reports
 ├─ Account                                   (2)
 ├─ Campus Drive                              (3)
 ├─ Lead                                      (8)
 └─ Opportunity                               (1)
07 Marketing Reports
 ├─ Communication Attribution                 (5)
 └─ Call Details (Mcube)                      (5)
07 Marketing – WhatsApp Reports    [separate] (5)
07 Marketing – Lead Source History [separate] (1)
08 Channel Partners – KollegeApply [separate] (2)
09 Admin – Active Reports (from Archive)      (46)   new, no shares (same access as Archive today)
99 Archive – Reports                          (248)
99 Archive – <old folder name>                (0)    old folders emptied by the move, plus folders already empty
```

- **Folders already empty that get the 99 Archive prefix:** Daily Reports, Usage Reports, Ahmedabad University Reports, Marketing Campaign Reports, Marketing Cloud Admin, KolleageApply, CDC – Contact Reports, Activity 360 Reports, CDC Team, NPSP Constituent / Dashboard / Fundraising Reports.
- **Unchanged:** Private Reports, Public Reports, the PRM folders and the ExactTarget/NPSP managed folders (15 private reports).

### Dashboard folders

| Folder (new label) | Was | Dashboards |
|---|---|---|
| 01 Leadership – CEO Dashboards | CEO Dashboard | 2 |
| 01 Leadership – Stakeholder Dashboards | Stakeholder Reports | 11 |
| 02 UG – Dashboards (Top Level) | UG Dashboards - Top Level | 3 |
| 02 UG – Dashboards (User Level) | UG Dashboards - User Level | 1 |
| 03 Graduate – Dashboards | Graduation Dashboards | 3 |
| 04 PhD – Dashboards | PhD Dashboard | 2 |
| 05 Exec Ed – Dashboards | Lead Dashboard Executive Education | 2 |
| 07 Marketing – Communication Dashboards | Commincation | 1 |
| 07 Marketing – WhatsApp Dashboards | WhatsApp Dashboards | 1 |
| 07 Marketing – Call Analytics (Mcube) | Mcube | 1 |
| 09 Admin – Active Dashboards (from Archive) | **New**, salesforce.admin Edit (same as Archive today) | 10 |
| 99 Archive – Dashboards | Archive Dashboard | 15 |
| 99 Archive – *original name* (empty) | Company Dashboards, Ahmedabad University Dashboard, Nupur's Dashboard, Executive Education & CDC Dashboard, Executive Education & CDC Dashboard AS, Opportunity, Undergrad Dashboard Reports, South, CDC Dashboards, NPSP Dashboards | 0 |
| Unchanged | Private Dashboards, PRM folders | 2 private |

### Totals: before → after

| | Before | After |
|---|---|---|
| Reports in live (non-archive) folders | 302 | 248 (202 + 46 brought out of Archive), plus 15 private |
| Reports in Archive | 209 | 248 |
| Dashboards in live folders | 39 | 39 (29 + 10 brought out of Archive) |
| Dashboards in Archive | 15 | 15 |
| Reports filtered on AY2026 or earlier (kept) | 53 | 0 |
| Top-level report folders that contain reports (excluding Private/Public) | 38 | 15 (7 main + 6 separate + 09 Admin + 99 Archive) |
| Folders deleted | – | 0 |
| Report / dashboard Ids changed | – | 0 |
| Access removed from live reports | – | None |
| Access added | – | Only within the same team (UG leadership, Graduate team) |

## When implementation starts

The usage data and the phase 1 dry run are from 12–13 Nov 2026. Before any phase runs:

1. Re-run the startup checks (org alias, connection).
2. Re-query report last-run dates and dashboard usage. Recalculate the keep/archive lists, because reports may have been used or changed since.
3. Re-retrieve the affected reports and rebuild the phase 1 files from the current versions. Re-run the dry run.
4. Show the deployment confirmation block and wait for `YES` (`YES-UAT` for the sandbox move test).

Open question still to answer: rename the 4 reports whose names say 2026 (UG Lead Report - 2026, UG Lead Report - 2026 UP, Undergraduation Opportunities - 2026, Total Leads Admission Year 2026)?

## Rollback

| Phase | Rollback |
|---|---|
| 1 | Redeploy `backup/admission-year-filter_2026-11-13/before/` |
| 3–4 | Run the move script in reverse using the logged original folder Ids. Ids never change. |
| 5 | Move reports back to their old folders using the logged folder Ids, then redeploy the old folder labels from `backup/analytics_2026-11-12/`. The new folders are left empty (no deletion). |

Nothing is deleted, so every phase is reversible.

## Stakeholder impact

- **UG, Graduate, PhD and Exec Ed teams:** reports and dashboards switch from AY2026 to AY2027 numbers.
- **Users of the 85 archived reports and 10 archived dashboards** lose access, because Archive is admin-only. Restoring an item is one move.
- **All users** see new folder labels. Links and dashboards keep working.
- Notify the UG, Graduate (AMSOM/MTech/Masters), PhD, Executive Education, CDC and Communication teams before phases 1 and 3.

## Follow-ups (not in this scope)

- 36 sets of duplicate report names (e.g. "Leads by Status" ×6).
- 14 dashboards with inactive running users.
- External integration users with Manage access on the PRM folders.
- Naming convention and description policy for new reports.
