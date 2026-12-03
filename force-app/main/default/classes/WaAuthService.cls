/**
 * @description Gatekeeper for every WhatsApp Template Manager API call: checks the feature flag and the
 *              access key sent in the X-Admin-Key header against the active WA_Access_Key__c rows, and
 *              returns an AccessGrant saying which WhatsApp numbers (WABA IDs) that key may use.
 *              Headers are read case-insensitively because HTTP/2 lowercases them. Keys are compared as
 *              SHA-256 digests in constant time, and every active row is compared so timing does not reveal
 *              which row matched. A key found on more than one active row is refused (configuration error).
 *              No lockout or throttling, by user decision (2026-11-26).
 * @author AU Development Team
 * @date 2026-11-26
 * @version 2.0
 * @lastModified 2026-12-03
 */
public with sharing class WaAuthService {
    public static final String FEATURE_FLAG = 'WA_Template_Manager';
    /** Header name kept from version 1 so existing Postman collections keep working. */
    public static final String HEADER_ADMIN_KEY = 'X-Admin-Key';
    private static final String DIGEST_ALGORITHM = 'SHA-256';
    private static final Pattern WABA_ID_PATTERN = Pattern.compile('^[0-9]{5,25}$');
    private static final String WABA_ID_SEPARATORS = '[,;\\s]+';

    @TestVisible
    private static final String MSG_SWITCHED_OFF = 'The WhatsApp Template Manager is switched off. Ask your Salesforce admin to turn on the WA Template Manager feature flag.';
    @TestVisible
    private static final String MSG_KEY_NOT_SET = 'No access keys have been set up yet. Ask your Salesforce admin to add one in Setup > Custom Settings > WA Access Key.';
    @TestVisible
    private static final String MSG_KEY_MISSING = 'Enter your access key to continue.';
    @TestVisible
    private static final String MSG_KEY_WRONG = 'The access key is incorrect or no longer active. Check it and try again.';
    @TestVisible
    private static final String MSG_KEY_DUPLICATE = 'This access key is set up more than once. Ask your Salesforce admin to give each WA Access Key row its own key.';

    /**
     * @description What the signed-in access key may do.
     */
    public class AccessGrant {
        /** Name of the WA_Access_Key__c row; stored in WA_Template_Log__c, never the key itself. */
        public String keyName;
        public Boolean allNumbers = false;
        public Set<String> wabaIds = new Set<String>();

        /**
         * @description True when this key may use the given WABA ID.
         * @param wabaId WhatsApp Business Account ID
         * @return Boolean
         */
        public Boolean canUse(String wabaId) {
            return String.isNotBlank(wabaId) && (allNumbers || wabaIds.contains(wabaId.trim()));
        }
    }

    /**
     * @description Throws WaException (503 or 401) unless the feature is on and the key matches exactly one
     *              active access key.
     * @param request the incoming REST request
     * @return the grant of the matching key
     */
    public static AccessGrant authorize(RestRequest request) {
        if (!FeatureFlagService.isEnabled(FEATURE_FLAG)) {
            throw WaException.of(WaException.HTTP_TRY_LATER, MSG_SWITCHED_OFF);
        }
        List<WA_Access_Key__c> activeKeys = WaConfigSelector.getActiveAccessKeys();
        if (activeKeys.isEmpty()) {
            throw WaException.of(WaException.HTTP_TRY_LATER, MSG_KEY_NOT_SET);
        }
        String suppliedKey = getHeader(request, HEADER_ADMIN_KEY);
        if (String.isBlank(suppliedKey)) {
            throw WaException.of(401, MSG_KEY_MISSING);
        }

        String suppliedDigest = digest(suppliedKey);
        List<WA_Access_Key__c> matches = new List<WA_Access_Key__c>();
        // CPU: one SHA-256 per active row; a handful of rows costs well under 1 ms.
        for (WA_Access_Key__c accessKey : activeKeys) {
            if (digestsMatch(suppliedDigest, digest(accessKey.Key__c))) {
                matches.add(accessKey);
            }
        }
        if (matches.isEmpty()) {
            throw WaException.of(401, MSG_KEY_WRONG);
        }
        if (matches.size() > 1) {
            List<String> names = new List<String>();
            for (WA_Access_Key__c accessKey : matches) {
                names.add(accessKey.Name);
            }
            throw WaException.logged(WaException.HTTP_TRY_LATER, MSG_KEY_DUPLICATE, 'Same key on WA Access Key rows: ' + String.join(names, ', '));
        }
        return toGrant(matches[0]);
    }

    /**
     * @description Reads a request header ignoring case.
     * @param request the REST request
     * @param name header name in any case
     * @return the header value, or null
     */
    public static String getHeader(RestRequest request, String name) {
        if (request == null || request.headers == null || String.isBlank(name)) {
            return null;
        }
        for (String key : request.headers.keySet()) {
            if (key != null && key.equalsIgnoreCase(name)) {
                return request.headers.get(key);
            }
        }
        return null;
    }

    @TestVisible
    private static AccessGrant toGrant(WA_Access_Key__c accessKey) {
        AccessGrant grant = new AccessGrant();
        grant.keyName = accessKey.Name;
        grant.allNumbers = accessKey.All_Numbers__c == true;
        if (String.isNotBlank(accessKey.WABA_Ids__c)) {
            for (String part : accessKey.WABA_Ids__c.split(WABA_ID_SEPARATORS)) {
                String wabaId = part.trim();
                if (WABA_ID_PATTERN.matcher(wabaId).matches()) {
                    grant.wabaIds.add(wabaId);
                }
            }
        }
        return grant;
    }

    @TestVisible
    private static Boolean keysMatch(String supplied, String configured) {
        return digestsMatch(digest(supplied), digest(configured));
    }

    private static Boolean digestsMatch(String first, String second) {
        Integer difference = 0;
        for (Integer i = 0; i < second.length(); i++) {
            difference |= first.charAt(i) ^ second.charAt(i);
        }
        return difference == 0;
    }

    private static String digest(String value) {
        return EncodingUtil.convertToHex(Crypto.generateDigest(DIGEST_ALGORITHM, Blob.valueOf(value)));
    }
}
