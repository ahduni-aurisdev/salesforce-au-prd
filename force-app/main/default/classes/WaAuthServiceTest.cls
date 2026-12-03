/**
 * @description Tests WaAuthService: feature flag, access key checks (all numbers, limited, inactive,
 *              duplicate, none set up), WABA ID parsing, case-insensitive headers and the constant-time
 *              key comparison.
 * @author AU Development Team
 * @date 2026-11-26
 * @version 2.0
 * @lastModified 2026-12-03
 */
@IsTest
private class WaAuthServiceTest {
    @IsTest
    static void allNumbersKeyIsAccepted() {
        WaTestSupport.configure();
        RestRequest request = new RestRequest();
        request.addHeader('X-ADMIN-KEY', WaTestSupport.ADMIN_KEY);

        WaAuthService.AccessGrant grant = WaAuthService.authorize(request);

        Assert.areEqual(WaTestSupport.KEY_NAME_ALL, grant.keyName, 'The matching row name is returned');
        Assert.isTrue(grant.allNumbers, 'All Numbers is carried into the grant');
        Assert.isTrue(grant.canUse(WaTestSupport.WABA_ACTIVE), 'All Numbers can use any number');
        Assert.isFalse(grant.canUse(' '), 'A blank number is never allowed');
        Assert.areEqual(WaTestSupport.ADMIN_KEY, WaAuthService.getHeader(request, 'x-admin-key'), 'Header lookup should ignore case');
    }

    @IsTest
    static void limitedKeyGetsOnlyItsNumbers() {
        WaTestSupport.configure();
        RestRequest request = new RestRequest();
        request.addHeader('x-admin-key', WaTestSupport.LIMITED_KEY);

        WaAuthService.AccessGrant grant = WaAuthService.authorize(request);

        Assert.areEqual(WaTestSupport.KEY_NAME_LIMITED, grant.keyName, 'The limited row matched');
        Assert.isFalse(grant.allNumbers, 'Limited key is not All Numbers');
        Assert.isTrue(grant.canUse(WaTestSupport.WABA_SECOND), 'Listed number is allowed');
        Assert.isFalse(grant.canUse(WaTestSupport.WABA_ACTIVE), 'Unlisted number is refused');
    }

    @IsTest
    static void wabaIdListIsParsedLeniently() {
        WA_Access_Key__c row = new WA_Access_Key__c(Name = 'Parse', Key__c = 'k', Active__c = true,
            WABA_Ids__c = ' 111111111111111 ,222222222222222;333333333333333\n444444444444444,, abc, 12 ');

        WaAuthService.AccessGrant grant = WaAuthService.toGrant(row);

        Assert.areEqual(4, grant.wabaIds.size(), 'Commas, semicolons, spaces and new lines all separate IDs; junk is dropped');
        Assert.isTrue(grant.canUse('444444444444444'), 'ID after a new line is read');
        Assert.isFalse(grant.canUse('abc'), 'Non-numeric entries are ignored');
        Assert.isFalse(grant.canUse('12'), 'Too-short entries are ignored');
        Assert.isFalse(WaAuthService.toGrant(new WA_Access_Key__c(Name = 'Empty', Key__c = 'k')).allNumbers, 'Unticked All Numbers stays false');
    }

    @IsTest
    static void rejectsWithCorrectStatus() {
        WaTestSupport.configure();
        RestRequest noKey = new RestRequest();
        RestRequest wrongKey = new RestRequest();
        wrongKey.addHeader('x-admin-key', WaTestSupport.ADMIN_KEY + 'x');
        RestRequest inactiveKey = new RestRequest();
        inactiveKey.addHeader('x-admin-key', WaTestSupport.INACTIVE_KEY);

        Assert.areEqual(401, capture(noKey).statusCode, 'Missing key');
        Assert.areEqual(WaAuthService.MSG_KEY_MISSING, capture(noKey).getMessage(), 'Asks for the key');
        Assert.areEqual(401, capture(wrongKey).statusCode, 'Wrong key');
        Assert.areEqual(401, capture(null).statusCode, 'No request at all');
        Assert.areEqual(WaAuthService.MSG_KEY_WRONG, capture(inactiveKey).getMessage(), 'Inactive key cannot sign in');

        WaConfigSelector.accessKeysOverride = new List<WA_Access_Key__c>{
            new WA_Access_Key__c(Name = 'Blank', Key__c = '  ', Active__c = true, All_Numbers__c = true)
        };
        Assert.areEqual(WaException.HTTP_TRY_LATER, capture(wrongKey).statusCode, 'No usable key configured');
        Assert.areEqual(WaAuthService.MSG_KEY_NOT_SET, capture(wrongKey).getMessage(), 'Explains no keys are set up');

        FeatureFlagService.testOverrides.put(WaAuthService.FEATURE_FLAG, false);
        Assert.areEqual(WaAuthService.MSG_SWITCHED_OFF, capture(wrongKey).getMessage(), 'Feature switched off');
    }

    @IsTest
    static void duplicateKeyIsRefusedAndLogged() {
        WaTestSupport.configure();
        WaConfigSelector.accessKeysOverride.add(
            new WA_Access_Key__c(Name = 'Copy', Key__c = WaTestSupport.ADMIN_KEY, Active__c = true, WABA_Ids__c = WaTestSupport.WABA_SECOND)
        );
        RestRequest request = new RestRequest();
        request.addHeader('x-admin-key', WaTestSupport.ADMIN_KEY);

        WaException error = capture(request);

        Assert.areEqual(WaException.HTTP_TRY_LATER, error.statusCode, 'Duplicate key is a configuration error');
        Assert.areEqual(WaAuthService.MSG_KEY_DUPLICATE, error.getMessage(), 'Explains the key is set up twice');
        Assert.isTrue(error.logFailure, 'Duplicate keys are logged for the admin');
        Assert.isTrue(error.detail.contains('Copy') && error.detail.contains(WaTestSupport.KEY_NAME_ALL), 'Log names both rows, never the key');
        Assert.isFalse(error.detail.contains(WaTestSupport.ADMIN_KEY), 'The key value is never logged');
    }

    @IsTest
    static void keyComparisonIsExact() {
        Assert.isTrue(WaAuthService.keysMatch('Abc-123', 'Abc-123'), 'Same key matches');
        Assert.isFalse(WaAuthService.keysMatch('abc-123', 'Abc-123'), 'Keys are case-sensitive');
        Assert.isFalse(WaAuthService.keysMatch('Abc-123 ', 'Abc-123'), 'Whitespace matters');
        Assert.isNull(WaAuthService.getHeader(new RestRequest(), null), 'Blank header name returns null');
    }

    private static WaException capture(RestRequest request) {
        try {
            WaAuthService.authorize(request);
        } catch (WaException caught) {
            return caught;
        }
        Assert.fail('Expected WaException');
        return null;
    }
}
