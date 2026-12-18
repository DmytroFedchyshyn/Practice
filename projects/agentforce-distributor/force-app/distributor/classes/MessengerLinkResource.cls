/**
 * REST entry point for the messenger bridge (D-74): /services/apexrest/messenger-links/v1.
 *
 *   GET  ?channel=Telegram&userHash=<sha256 of the chat id>           which account the chat acts for
 *   POST {"action":"redeem","channel":"Telegram","userHash":"…","code":"…"}   link the chat with a one-time code
 *   POST {"action":"unlink","channel":"Telegram","userHash":"…"}              revoke the chat's link
 *
 * Answers {"accountId":"…"} with 200, or {"errorCode":"…"} with 400 (INVALID_REQUEST, INVALID_OR_EXPIRED_CODE) or
 * 404 (NOT_LINKED). Called by the bridge's API-only user only.
 */
@RestResource(urlMapping='/messenger-links/v1')
global with sharing class MessengerLinkResource {
    @HttpGet
    global static void lookUp() {
        RestRequest request = RestContext.request;
        respond(
            MessengerLinkService.findAccount(channelOf(request.params.get('channel')), request.params.get('userHash'))
        );
    }

    @HttpPost
    global static void change() {
        Map<String, Object> body;
        try {
            body = (Map<String, Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString());
        } catch (JSONException e) {
            respond(invalid());
            return;
        } catch (TypeException e) {
            respond(invalid());
            return;
        }
        String channel = channelOf((String) body.get('channel'));
        String userHash = (String) body.get('userHash');
        String action = (String) body.get('action');
        if (action == 'redeem') {
            respond(MessengerLinkService.redeem(channel, userHash, (String) body.get('code')));
        } else if (action == 'unlink') {
            respond(MessengerLinkService.unlink(channel, userHash));
        } else {
            respond(invalid());
        }
    }

    /** Only Telegram so far; an unknown channel is answered as a chat that is not linked. */
    private static String channelOf(String value) {
        return value == MessengerLinkService.TELEGRAM ? value : null;
    }

    private static MessengerLinkService.LinkResult invalid() {
        MessengerLinkService.LinkResult result = new MessengerLinkService.LinkResult();
        result.errorCode = 'INVALID_REQUEST';
        return result;
    }

    @TestVisible
    private static void respond(MessengerLinkService.LinkResult result) {
        RestResponse response = RestContext.response;
        response.addHeader('Content-Type', 'application/json');
        if (result.success) {
            response.statusCode = 200;
            response.responseBody = Blob.valueOf(
                JSON.serialize(new Map<String, Object>{ 'accountId' => result.accountId })
            );
            return;
        }
        response.statusCode = result.errorCode == 'NOT_LINKED' ? 404 : 400;
        response.responseBody = Blob.valueOf(
            JSON.serialize(new Map<String, Object>{ 'errorCode' => result.errorCode })
        );
    }
}
