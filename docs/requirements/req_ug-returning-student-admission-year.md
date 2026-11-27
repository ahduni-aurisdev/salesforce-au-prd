# UG returning students: new Lead and Opportunity per admission year, one Account

- **Source:** Reconciliation of the Auris "Admission Manager" export (UG, Admission Year 2027) against au-prod, done with the user on 2026-11-26 and 2026-11-27.
- **Captured:** 2026-11-27
- **Status:** Deployed to au-uat (2026-11-27, deploys `0Afft000000Sf1qCAC` + `0Afft000000SfufCAC`, end-to-end tested) and au-prod (2026-11-27, deploy `0Affv0000014vAPCAY`). Awaiting user validation on the next real returning student. One-time clean-up of the 8 affected students not done yet.

## Problem
The Auris export had 563 UG 2027 applications. au-prod had 559 UG Opportunities for Admission Year 2027.

| Finding | Count | Students |
|---|---|---|
| Student has no 2027 Opportunity | 5 + 1 test record | Ved Raval (90000259), Pruthvirajsinh Songara (90000718), Khush Parikh (90001475), Vaibhav Rao (90001556), Dev Gandha (90000574); Swarnmani Singh (90000213) is a test record |
| Second 2027 application missing | 3 | Nihar Parmar (90000635), Ridham Bhuta (90000977), Rishan Khambholja (90000987) |
| Extra placeholder Opportunity (registration number + "-G1", no programme) | 5 | Prit Thakkar, Tanushree Gandhi, Parikh Heli, Navya Parikh, Dhruv Sanghvi |
| Wrong name and no email | 1 | "Rohan Reddy" Opportunity `006fv00000auJZVAA2` belongs to Vivaan Bhagyesh Shah (90000280) |

## Root cause (the 8 missing Opportunities)
All 8 students also applied for Admission Year 2026.
1. `saveWebTo_YourProfileData.handleDuplicateLeadUndergraduation` matched the 2027 registration to the 2026 Lead by Email + Phone, with **no admission-year check**. The 2026 Lead was overwritten with the 2027 Registration Number and Admission Year. Ved Raval's Lead history shows this on 29-Oct-2026. The Masters version (`handleDuplicateLeadMasters`) already checks admission year.
2. `LeadConversionService` matched existing Opportunities by Account + group tag only, with **no admission-year check**. It found the 2026 Opportunity, overwrote its programmes, and created no 2027 Opportunity.

## Confirmed business rule (user, 2026-11-27)
- A returning student applying for a new admission year gets a **new Lead** and a **new Opportunity** for that year.
- The earlier year's Lead and Opportunity are not changed.
- The student always has **one person Account**: the new Lead converts into the existing Account.

## Lead matching rule (user decision, 2026-11-27)
- Auris always sends `admissionYear`.
- An existing UG Lead with the same Email + Phone is updated **only if its admission year equals the incoming admission year**. Otherwise a new Lead is created.
- This also applies to Leads with a blank, "Not Specified" or future (2028+) admission year, such as website enquiries. In au-prod on 2026-11-27 there were 52,590 UG Leads with a blank year, 86 "Not Specified" and 5,408 with 2028–2031. If such a student registers on Auris for 2027, a new 2027 Lead is created and the enquiry Lead is kept unchanged. The user confirmed this after being shown the duplicate-Lead impact.
- The Registration Number match is unchanged.

## Known limitation
For the 8 students already affected, the Lead was reused, so its group slot still holds the 2026 application number. A new 2027 Opportunity built from that Lead copies that number. Their slot application numbers must be corrected as part of the one-time clean-up.

## Changes
| Component | Change |
|---|---|
| `saveWebTo_YourProfileData` | UG Email + Phone duplicate match only returns a Lead from the incoming admission year (payload `admissionYear`, else the `Admission_Year` label). The Registration Number match is unchanged. |
| `LeadConversionService` | Branch A: a new-year Lead converts into the student's existing person Account (earlier converted Lead with the same record type, Email and last 10 phone digits). Branch B, the `personAccountId` route and the response list only use Opportunities of the same admission year. The `personAccountId` route picks the converted Lead with the payload Registration Number. |
| `saveWebTo_YourProfileData_Test` | The duplicate-candidate test Lead now has the default Admission Year, matching the new rule. |
| `UGReturningStudentAdmissionYearTest` | New test class: new Lead for a new year, same-year reuse, Branch A same Account, Branch B new-year and same-year Opportunity, `personAccountId` route, helper edge cases, 200-record filter. |

- **Feature flag:** none. The user decided on 2026-11-27 that this is a bug fix, not a feature, so no flag is used.
- **Rollback:** re-deploy the previous versions of the two classes from the backup retrieve.
- **Risk:** Medium (live Auris integration).
- **Stakeholders:** UG admissions team, Auris team (no payload or API contract change).

## Not in this change (separate steps, need separate approval)
- Create the 8 missing 2027 Opportunities (preferably by Auris re-sending them after the fix) and restore the overwritten 2026 Opportunity programmes.
- Close the 5 placeholder Opportunities after admissions confirms they are not real applications.
- Correct the "Rohan Reddy" Opportunity.
- Find all other returning UG students affected the same way.

## Decision: placeholder Opportunities (user, 2026-11-27)
The 5 placeholder Opportunities (registration number + "-G1", no programme) are **not deleted** and stay unchanged: `006fv00000a3R29AAE` (Prit Thakkar), `006fv00000aLGcwAAG` (Tanushree Gandhi), `006fv00000apEllAAE` (Parikh Heli), `006fv00000bPOGMAA4` (Navya Parikh), `006fv00000bbHHXAA2` (Dhruv Sanghvi). Their Lead and Account group slots are also unchanged. As a result, Salesforce 2027 counts will stay 5 above the Auris export for these students.

## Decision: Auris application number and status are the source of truth (user, 2026-11-27)
- Salesforce never generates an application number; blank stays blank until Auris sends one.
- When Auris sends an application number (conversion API or Admission form) that differs from the one in Salesforce, it replaces it on the Opportunity and on the Lead group slot. A blank incoming number changes nothing. Application date rule unchanged (written only when blank).
- When Auris sends leadStatus "Application Submitted" for an already-converted Lead, the Lead status is set to "Application Submitted".
- Deployed: au-uat `0Afft000000SkUZCA0`, au-prod `0Affv0000014yrRCAQ` (2026-11-27). Existing Leads are fixed by a separate data update (pending approval).
