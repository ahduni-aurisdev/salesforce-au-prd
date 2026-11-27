# Requirements index

| Type | File | Description |
|------|------|-------------|
| Requirements | [req_ug-returning-student-admission-year.md](req_ug-returning-student-admission-year.md) | UG returning students: new Lead + Opportunity per admission year, one person Account. Root cause of the 2027 Auris vs Salesforce gap. Deployed to au-uat and au-prod 2026-11-27; awaiting validation; clean-up of 8 students pending. |
| Requirements | [req_ug-department-aliases.md](req_ug-department-aliases.md) | Accept both UG department names in Auris Lead selection, routing and validation. |
| Requirements | [req_report-dashboard-restructure.md](req_report-dashboard-restructure.md) | Restructure au-prod report/dashboard folders by business unit; archive items not run in 6 months (no deletion); move Admission Year 2026 filters to 2027. Communication – Marketing Attribution AdmY2027 dashboard + 5 reports protected (always kept). Plan approved 2026-11-13; on hold until the user says to implement. |
| Requirements | [req_mba-rendezvous-lead-api.md](req_mba-rendezvous-lead-api.md) | Real-time lead API for MBA Rendezvous (AMSoM MBA portal) via existing /saveLead endpoint + new typeOfForm mapping. Plan drafted 2026-11-16, awaiting approval. |
| Requirements | [req_report-dashboard-restructure_inventory.csv](req_report-dashboard-restructure_inventory.csv) | Per-item inventory (565 rows) with keep/archive decision. |
| Requirements | [req_whatsapp-template-manager.md](req_whatsapp-template-manager.md) | Public-Site tool (VF + Apex REST) to create/list WhatsApp templates (no delete) on Meta via Named Credential `Meta_Graph`. Plan approved 2026-11-26; target `au-uat` only. |
| Requirements | [req_partner-lead-portal.md](req_partner-lead-portal.md) | Read-only Public Site portal where lead partners log in (custom auth, one login per company) and view Leads whose Multi_Select_Lead_Source__c includes their source. Clarified 2026-11-27; plan pending. |
| Requirements | [req_programme-wise-attribution-report.md](req_programme-wise-attribution-report.md) | Programme-wise attribution report (AURIS applications + leads by channel: PW/OW/Meta/LinkedIn/Google Ads). AY2027, new Marketing_Channel__c formula + 2 reports on Communication dashboard. Deployed to au-prod 2026-11-18; awaiting user validation. |
