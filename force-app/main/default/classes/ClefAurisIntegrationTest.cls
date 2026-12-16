/**
 * @description Tests for the CLeF Auris integration (15-Dec-2026):
 *              - Registration API (saveWebTo_YourProfileData): CLeF Lead create / update,
 *                registrationNumber optional, duplicate rule Department + Admission Year +
 *                programme + Email (+ Phone when sent), CLeF Auris_Form_Mapping records.
 *              - Conversion API (LeadConversionService, Masters path): CLeF Opportunity starts at
 *                "Application Received" with the CLeF record type and Track_Preferences__c;
 *                registrationNumber / phone / trackPreferences saved on the Lead.
 *              - Validation rule CLeF_Lost_Reason_Required.
 *              - Regression: Masters registration and conversion are unchanged.
 * @author Jitendra Varma
 * @date 15-Dec-2026
 * @version 1.0
 * @lastModified 15-Dec-2026
 */
@IsTest
private class ClefAurisIntegrationTest {

    private static final String CLEF = 'CLeF';
    private static final String MASTERS = 'Masters';
    private static final String REGISTRATION_FORM = 'Auris_Registration_Form';
    private static final String ADMISSION_YEAR = 'Admission Year - 2027';
    private static final String OTHER_ADMISSION_YEAR = 'Admission Year - 2026';
    private static final String CLEF_PROGRAMME = 'Ahmedabad Grand Challenge Programme';
    private static final String CLEF_STAGE = 'Application Received';
    private static final String CONVERTED_STATUS = 'Application Submitted';
    private static final String BULK_EMAIL_PREFIX = 'clef.bulk';
    private static final String BULK_EMAIL_DOMAIN = '@clef-test.com';
    private static final Integer BULK_SIZE = 200;
    private static final String LOST_REASON = 'Others';

    @TestSetup
    static void setupData() {
        Id clefLeadRt = recordTypeId('Lead', CLEF);
        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < BULK_SIZE; i++) {
            leads.add(new Lead(
                RecordTypeId = clefLeadRt,
                FirstName = 'Bulk',
                LastName = 'Student ' + i,
                Email = BULK_EMAIL_PREFIX + i + BULK_EMAIL_DOMAIN,
                Department__c = CLEF,
                Admission_Year__c = ADMISSION_YEAR,
                Preferred_Programme__c = CLEF_PROGRAMME,
                Status = 'New Lead'
            ));
        }
        insert leads;
    }

    // ───────────────────────────── helpers ─────────────────────────────

    private static Id recordTypeId(String objectName, String developerName) {
        return Schema.getGlobalDescribe().get(objectName).getDescribe()
            .getRecordTypeInfosByDeveloperName().get(developerName).getRecordTypeId();
    }

    private static Map<String, Object> clefRegistration(String email) {
        return new Map<String, Object>{
            'department' => CLEF,
            'typeOfForm' => REGISTRATION_FORM,
            'leadStatus' => 'Application Initiated',
            'email' => email,
            'firstName' => 'Mihir',
            'middleName' => '',
            'lastName' => 'Raval',
            'leadSource' => '',
            'admissionYear' => ADMISSION_YEAR,
            'registrationDate' => '2026-12-08',
            'programmeInterestedIn' => CLEF_PROGRAMME,
            'schoolName' => 'Gurukul',
            'url' => 'https://example.com/agcpadm-portal',
            'utm_source' => 'google',
            'utm_medium' => 'cpc',
            'utm_campaign' => 'agcp-2027',
            'utm_content' => 'banner',
            'utm_term' => 'grand challenges'
        };
    }

    private static Lead newClefLead(String email) {
        Lead lead = new Lead(
            RecordTypeId = recordTypeId('Lead', CLEF),
            FirstName = 'Conv',
            LastName = 'Student',
            Email = email,
            Department__c = CLEF,
            Admission_Year__c = ADMISSION_YEAR,
            Preferred_Programme__c = CLEF_PROGRAMME,
            Status = 'Application Initiated'
        );
        insert lead;
        return lead;
    }

    private static Lead queryForConversion(Id leadId) {
        return [SELECT Id, RecordTypeId, RecordType.DeveloperName FROM Lead WHERE Id = :leadId];
    }

    private static Map<String, Object> clefConversion(Id leadId, String applicationNumber) {
        return new Map<String, Object>{
            'leadId' => leadId,
            'leadStatus' => CONVERTED_STATUS,
            'registrationNumber' => 'AGCP2027-100003',
            'phone' => '+91 98765-43210',
            'admissionYear' => ADMISSION_YEAR,
            'trackPreferences' => 'Track A, Track B , track a,, ',
            'ProgramsInterestedIn' => new List<Object>{
                new Map<String, Object>{ 'ProgramName' => CLEF_PROGRAMME, 'applicationNumber' => applicationNumber }
            }
        };
    }

    // ───────────────────────────── registration ─────────────────────────────

    @IsTest
    static void registrationCreatesClefLeadWithoutRegistrationNumberOrPhone() {
        Test.startTest();
        Id leadId = saveWebTo_YourProfileData.processSingleRecord(clefRegistration('new.student@clef-test.com'));
        Test.stopTest();

        Lead lead = [
            SELECT RecordTypeId, Department__c, Status, Email, FirstName, LastName, Admission_Year__c,
                   Preferred_Programme__c, Programme_Interested_in__c, School__c, URL__c, Registration_Date__c,
                   UTM_Source__c, UTM_Medium__c, UTM_Campaign__c, UTM_Content__c, UTM_Term__c,
                   Registration_Number__c, Phone
            FROM Lead WHERE Id = :leadId
        ];
        System.assertEquals(recordTypeId('Lead', CLEF), lead.RecordTypeId, 'A CLeF registration must create a CLeF Lead');
        System.assertEquals(CLEF, lead.Department__c, 'Department must come from the payload');
        System.assertEquals('Application Initiated', lead.Status, 'Status must come from leadStatus');
        System.assertEquals('Mihir', lead.FirstName, 'First name must be mapped');
        System.assertEquals('Raval', lead.LastName, 'Last name must be mapped');
        System.assertEquals(ADMISSION_YEAR, lead.Admission_Year__c, 'Admission year must be mapped');
        System.assertEquals(CLEF_PROGRAMME, lead.Preferred_Programme__c, 'programmeInterestedIn must fill Preferred_Programme__c');
        System.assertEquals(CLEF_PROGRAMME, lead.Programme_Interested_in__c, 'programmeInterestedIn must fill Programme_Interested_in__c');
        System.assertEquals('Gurukul', lead.School__c, 'schoolName must fill School__c');
        System.assertEquals('https://example.com/agcpadm-portal', lead.URL__c, 'url must fill URL__c');
        System.assertEquals(Date.newInstance(2026, 12, 8), lead.Registration_Date__c, 'registrationDate must be mapped');
        System.assertEquals('google', lead.UTM_Source__c, 'utm_source must be mapped');
        System.assertEquals('cpc', lead.UTM_Medium__c, 'utm_medium must be mapped');
        System.assertEquals('agcp-2027', lead.UTM_Campaign__c, 'utm_campaign must be mapped');
        System.assertEquals('banner', lead.UTM_Content__c, 'utm_content must be mapped');
        System.assertEquals('grand challenges', lead.UTM_Term__c, 'utm_term must be mapped');
        System.assertEquals(null, lead.Registration_Number__c, 'No registration number was sent');
        System.assertEquals(null, lead.Phone, 'No phone was sent');
    }

    @IsTest
    static void registrationUpdatesExistingClefLeadOnSameEmailYearProgramme() {
        Map<String, Object> payload = clefRegistration('repeat.student@clef-test.com');
        Id firstId = saveWebTo_YourProfileData.processSingleRecord(payload);

        payload.put('firstName', 'Mihirbhai');
        Test.startTest();
        Id secondId = saveWebTo_YourProfileData.processSingleRecord(payload);
        Test.stopTest();

        System.assertEquals(firstId, secondId, 'The same CLeF student must update the existing Lead');
        System.assertEquals('Mihirbhai', [SELECT FirstName FROM Lead WHERE Id = :firstId].FirstName,
            'The existing Lead must take the new first name');
        System.assertEquals(1, [SELECT COUNT() FROM Lead WHERE Email = 'repeat.student@clef-test.com'],
            'No duplicate Lead may be created');
    }

    @IsTest
    static void registrationCreatesNewLeadForOtherYearOrProgramme() {
        Map<String, Object> payload = clefRegistration('multi.student@clef-test.com');
        Id originalId = saveWebTo_YourProfileData.processSingleRecord(payload);

        Map<String, Object> otherYear = clefRegistration('multi.student@clef-test.com');
        otherYear.put('admissionYear', OTHER_ADMISSION_YEAR);
        Map<String, Object> otherProgramme = clefRegistration('multi.student@clef-test.com');
        otherProgramme.put('programmeInterestedIn', 'AGCP');

        Test.startTest();
        Id otherYearId = saveWebTo_YourProfileData.processSingleRecord(otherYear);
        Id otherProgrammeId = saveWebTo_YourProfileData.processSingleRecord(otherProgramme);
        Test.stopTest();

        System.assertNotEquals(originalId, otherYearId, 'A different admission year must create a new Lead');
        System.assertNotEquals(originalId, otherProgrammeId, 'A different programme must create a new Lead');
        System.assertEquals(3, [SELECT COUNT() FROM Lead WHERE Email = 'multi.student@clef-test.com'],
            'Three separate CLeF Leads are expected');
    }

    @IsTest
    static void registrationMatchesPhoneOnlyWhenSent() {
        Map<String, Object> withPhone = clefRegistration('phone.student@clef-test.com');
        withPhone.put('phone', '+919876500001');
        Id originalId = saveWebTo_YourProfileData.processSingleRecord(withPhone);

        Map<String, Object> noPhone = clefRegistration('phone.student@clef-test.com');
        Map<String, Object> samePhone = clefRegistration('phone.student@clef-test.com');
        samePhone.put('phone', '+91 98765-00001');
        Map<String, Object> otherPhone = clefRegistration('phone.student@clef-test.com');
        otherPhone.put('phone', '+919876500002');

        Test.startTest();
        Id noPhoneId = saveWebTo_YourProfileData.processSingleRecord(noPhone);
        Id samePhoneId = saveWebTo_YourProfileData.processSingleRecord(samePhone);
        Id otherPhoneId = saveWebTo_YourProfileData.processSingleRecord(otherPhone);
        Test.stopTest();

        System.assertEquals(originalId, noPhoneId, 'Without a phone, the Lead must match on the other four values');
        System.assertEquals(originalId, samePhoneId, 'The same phone (any format) must match the Lead');
        System.assertNotEquals(originalId, otherPhoneId, 'A different phone must create a new Lead');
    }

    @IsTest
    static void registrationMatchesTheRightLeadAmong200() {
        Map<String, Object> payload = clefRegistration(BULK_EMAIL_PREFIX + 150 + BULK_EMAIL_DOMAIN);
        Lead expected = [SELECT Id FROM Lead WHERE Email = :(BULK_EMAIL_PREFIX + 150 + BULK_EMAIL_DOMAIN)];

        Test.startTest();
        Id matchedId = saveWebTo_YourProfileData.processSingleRecord(payload);
        Test.stopTest();

        System.assertEquals(expected.Id, matchedId, 'The registration must update the matching Lead out of 200');
        System.assertEquals(BULK_SIZE, [SELECT COUNT() FROM Lead WHERE Email LIKE :(BULK_EMAIL_PREFIX + '%')],
            'No Lead may be added to the 200 bulk Leads');
    }

    @IsTest
    static void registrationWithoutEmailNeverMatches() {
        Map<String, Object> payload = clefRegistration(null);
        Test.startTest();
        Lead match = saveWebTo_YourProfileData.handleDuplicateLeadClef(payload, CLEF);
        Test.stopTest();
        System.assertEquals(null, match, 'A payload without email must never match an existing Lead');
    }

    @IsTest
    static void registrationRejectsUnknownProgramme() {
        Map<String, Object> payload = clefRegistration('bad.programme@clef-test.com');
        payload.put('programmeInterestedIn', 'Not A Real Programme');
        Boolean failed = false;
        Test.startTest();
        try {
            saveWebTo_YourProfileData.processSingleRecord(payload);
        } catch (DmlException e) {
            failed = true;
        }
        Test.stopTest();
        System.assert(failed, 'An unknown programme must be rejected by the restricted Preferred_Programme__c picklist');
        System.assertEquals(0, [SELECT COUNT() FROM Lead WHERE Email = 'bad.programme@clef-test.com'],
            'No Lead may be saved for a rejected registration');
    }

    @IsTest
    static void mastersRegistrationStillRequiresRegistrationNumber() {
        Map<String, Object> payload = new Map<String, Object>{
            'department' => MASTERS,
            'typeOfForm' => REGISTRATION_FORM,
            'email' => 'masters.noreg@clef-test.com',
            'lastName' => 'NoReg'
        };
        String message;
        Test.startTest();
        try {
            saveWebTo_YourProfileData.processSingleRecord(payload);
        } catch (saveWebTo_YourProfileData.CustomException e) {
            message = e.getMessage();
        }
        Test.stopTest();
        System.assertEquals('Missing required field: registrationNumber', message,
            'Masters must still require registrationNumber');
    }

    // ───────────────────────────── conversion ─────────────────────────────

    @IsTest
    static void firstConversionCreatesClefOpportunity() {
        Lead lead = newClefLead('convert.student@clef-test.com');
        Map<String, Object> responseMap = new Map<String, Object>();

        Test.startTest();
        LeadConversionService.convertLeadToAccountAndOpportunityMasters(
            queryForConversion(lead.Id), clefConversion(lead.Id, 'AGCP2027-100003-1'), responseMap);
        Test.stopTest();

        Lead converted = [
            SELECT IsConverted, ConvertedAccountId, Registration_Number__c, Phone, Track_Preferences__c
            FROM Lead WHERE Id = :lead.Id
        ];
        System.assert(converted.IsConverted, 'The CLeF Lead must be converted');
        System.assertEquals('AGCP2027-100003', converted.Registration_Number__c, 'registrationNumber must be saved on the Lead');
        System.assertEquals('+919876543210', converted.Phone, 'phone must be saved on the Lead without spaces or dashes');
        System.assertEquals('Track A;Track B', converted.Track_Preferences__c,
            'Tracks must be trimmed, de-duplicated and stored as multi-select values');

        Opportunity opp = [
            SELECT StageName, RecordTypeId, Track_Preferences__c, Application_Number__c,
                   Registration_Number__c, Phone__c, Preferred_Programme__c
            FROM Opportunity WHERE AccountId = :converted.ConvertedAccountId
        ];
        System.assertEquals(CLEF_STAGE, opp.StageName, 'A CLeF Opportunity must start at Application Received');
        System.assertEquals(recordTypeId('Opportunity', CLEF), opp.RecordTypeId, 'The Opportunity must use the CLeF record type');
        System.assertEquals('Track A;Track B', opp.Track_Preferences__c, 'Tracks must be saved on the Opportunity');
        System.assertEquals('AGCP2027-100003-1', opp.Application_Number__c, 'Application number must come from the payload');
        System.assertEquals('AGCP2027-100003', opp.Registration_Number__c, 'Registration number must reach the Opportunity');
        System.assertEquals('+919876543210', opp.Phone__c, 'Phone must reach the Opportunity');
        System.assertEquals(CLEF_PROGRAMME, opp.Preferred_Programme__c, 'Programme must come from the payload');
        System.assertEquals(recordTypeId('Account', CLEF),
            [SELECT RecordTypeId FROM Account WHERE Id = :converted.ConvertedAccountId].RecordTypeId,
            'The person Account must use the CLeF record type');
    }

    @IsTest
    static void alreadyConvertedClefLeadGetsNewClefOpportunity() {
        Lead lead = newClefLead('second.app@clef-test.com');
        LeadConversionService.convertLeadToAccountAndOpportunityMasters(
            queryForConversion(lead.Id), clefConversion(lead.Id, 'AGCP-APP-1'), new Map<String, Object>());

        Map<String, Object> secondPayload = clefConversion(lead.Id, 'AGCP-APP-2');
        secondPayload.put('trackPreferences', 'Track C');

        Test.startTest();
        LeadConversionService.convertLeadToAccountAndOpportunityMasters(
            queryForConversion(lead.Id), secondPayload, new Map<String, Object>());
        Test.stopTest();

        Opportunity second = [
            SELECT StageName, RecordTypeId, Track_Preferences__c
            FROM Opportunity WHERE Application_Number__c = 'AGCP-APP-2'
        ];
        System.assertEquals(CLEF_STAGE, second.StageName, 'The second CLeF Opportunity must start at Application Received');
        System.assertEquals(recordTypeId('Opportunity', CLEF), second.RecordTypeId, 'The second Opportunity must be CLeF');
        System.assertEquals('Track C', second.Track_Preferences__c, 'The second Opportunity must take its own payload tracks');
        System.assertEquals(2, [SELECT COUNT() FROM Opportunity WHERE Application_Number__c IN ('AGCP-APP-1', 'AGCP-APP-2')],
            'Exactly two Opportunities are expected');
    }

    @IsTest
    static void mastersConversionIgnoresClefValues() {
        Lead lead = new Lead(
            RecordTypeId = recordTypeId('Lead', MASTERS),
            FirstName = 'Masters',
            LastName = 'Regression',
            Email = 'masters.regression@clef-test.com',
            Registration_Number__c = 'MASTERS-REG-1',
            Status = 'Application Initiated'
        );
        insert lead;
        Map<String, Object> payload = clefConversion(lead.Id, 'MASTERS-APP-1');
        payload.put('ProgramsInterestedIn', new List<Object>{
            new Map<String, Object>{ 'ProgramName' => 'Master of Business Administration', 'applicationNumber' => 'MASTERS-APP-1' }
        });

        Test.startTest();
        LeadConversionService.convertLeadToAccountAndOpportunityMasters(
            [SELECT Id, RecordTypeId, RecordType.DeveloperName FROM Lead WHERE Id = :lead.Id], payload, new Map<String, Object>());
        Test.stopTest();

        Lead after = [SELECT Registration_Number__c, Track_Preferences__c FROM Lead WHERE Id = :lead.Id];
        System.assertEquals('MASTERS-REG-1', after.Registration_Number__c, 'A Masters Lead must not take the payload registration number');
        System.assertEquals(null, after.Track_Preferences__c, 'A Masters Lead must not get track preferences');
        Opportunity opp = [SELECT RecordTypeId, Track_Preferences__c FROM Opportunity WHERE Application_Number__c = 'MASTERS-APP-1'];
        System.assertEquals(recordTypeId('Opportunity', MASTERS), opp.RecordTypeId, 'A Masters Opportunity must keep the Masters record type');
        System.assertEquals(null, opp.Track_Preferences__c, 'A Masters Opportunity must not get track preferences');
    }

    // ───────────────────────────── helpers (unit) ─────────────────────────────

    @IsTest
    static void trackPreferencesParsing() {
        List<String> parts = new List<String>();
        for (Integer i = 0; i < BULK_SIZE; i++) {
            parts.add(' Track ' + Math.mod(i, 50) + ' ');
        }
        Test.startTest();
        String manyTracks = LeadConversionService.toMultiSelectValue(String.join(parts, ','));
        String blank = LeadConversionService.toMultiSelectValue('  , ,');
        String empty = LeadConversionService.toMultiSelectValue(null);
        Test.stopTest();
        System.assertEquals(50, manyTracks.split(';').size(), '200 values with repeats must give 50 distinct tracks');
        System.assert(manyTracks.startsWith('Track 0;Track 1;'), 'The order sent must be kept');
        System.assertEquals(null, blank, 'Only separators must give no value');
        System.assertEquals(null, empty, 'No input must give no value');
    }

    @IsTest
    static void clefHelpersLeaveOtherRecordTypesUnchanged() {
        Lead mastersLead = new Lead(RecordType = new RecordType(DeveloperName = MASTERS));
        Opportunity mastersOpp = new Opportunity(StageName = CONVERTED_STATUS);
        Map<String, Object> payload = clefConversion(null, 'X-1');

        Test.startTest();
        Boolean changed = LeadConversionService.applyClefLeadValues(mastersLead, payload);
        LeadConversionService.applyClefOpportunityValues(MASTERS, mastersOpp, payload);
        Test.stopTest();

        System.assertEquals(false, changed, 'A Masters Lead must not be changed');
        System.assertEquals(null, mastersLead.Registration_Number__c, 'A Masters Lead must not take the registration number');
        System.assertEquals(CONVERTED_STATUS, mastersOpp.StageName, 'A Masters Opportunity stage must not change');
        System.assertEquals(null, mastersOpp.Track_Preferences__c, 'A Masters Opportunity must not get tracks');
    }

    // ─────────── flow: Automation for Unqualified Status Incorrect Details ───────────

    @IsTest
    static void unqualifiedFlowSkipsOnlyBlankPhoneOnClef() {
        Lead clefBlankPhone = new Lead(RecordTypeId = recordTypeId('Lead', CLEF), LastName = 'Flow Blank',
            Email = 'flow.blank@clef-test.com', Department__c = CLEF, Status = 'Application Initiated');
        Lead clefShortPhone = new Lead(RecordTypeId = recordTypeId('Lead', CLEF), LastName = 'Flow Short',
            Email = 'flow.short@clef-test.com', Department__c = CLEF, Status = 'Application Initiated',
            Phone = '12345');
        Lead mastersBlankPhone = new Lead(RecordTypeId = recordTypeId('Lead', MASTERS), LastName = 'Flow Masters',
            Email = 'flow.masters@clef-test.com', Status = 'Application Initiated');

        Test.startTest();
        insert new List<Lead>{ clefBlankPhone, clefShortPhone, mastersBlankPhone };
        Test.stopTest();

        Map<Id, Lead> saved = new Map<Id, Lead>([
            SELECT Id, Status FROM Lead WHERE Id IN (:clefBlankPhone.Id, :clefShortPhone.Id, :mastersBlankPhone.Id)
        ]);
        System.assertEquals('Application Initiated', saved.get(clefBlankPhone.Id).Status,
            'A CLeF Lead with a blank phone must keep its status');
        System.assertEquals('Unqualified', saved.get(clefShortPhone.Id).Status,
            'A CLeF Lead with an invalid phone must still be Unqualified');
        System.assertEquals('Unqualified', saved.get(mastersBlankPhone.Id).Status,
            'A Masters Lead with a blank phone must still be Unqualified (unchanged behaviour)');
    }

    // ───────────────────────────── validation rule ─────────────────────────────

    @IsTest
    static void clefClosedLostRequiresLostReason() {
        Opportunity opp = new Opportunity(
            Name = 'CLeF Lost Reason Test',
            RecordTypeId = recordTypeId('Opportunity', CLEF),
            StageName = CLEF_STAGE,
            CloseDate = Date.today().addMonths(1)
        );
        insert opp;

        opp.StageName = 'Closed Lost';
        String errorMessage;
        Test.startTest();
        try {
            update opp;
        } catch (DmlException e) {
            errorMessage = e.getDmlMessage(0);
        }
        opp.Lost_Reason__c = LOST_REASON;
        update opp;
        Test.stopTest();

        System.assertEquals('Lost Reason is required when the stage is Closed Lost. Select a Lost Reason and save again.',
            errorMessage, 'Closing a CLeF Opportunity as lost without a reason must be blocked');
        System.assertEquals('Closed Lost', [SELECT StageName FROM Opportunity WHERE Id = :opp.Id].StageName,
            'With a Lost Reason the CLeF Opportunity must close as lost');
    }
}
