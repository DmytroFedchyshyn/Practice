@IsTest
private class MessengerLinkResourceTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    private static RestResponse call(String method, Map<String, String> params, String body) {
        RestRequest request = new RestRequest();
        request.requestURI = '/services/apexrest/messenger-links/v1';
        request.httpMethod = method;
        if (params != null) {
            request.params.putAll(params);
        }
        request.requestBody = body == null ? null : Blob.valueOf(body);
        RestContext.request = request;
        RestContext.response = new RestResponse();
        if (method == 'GET') {
            MessengerLinkResource.lookUp();
        } else {
            MessengerLinkResource.change();
        }
        return RestContext.response;
    }

    @IsTest
    static void redeemsLooksUpAndUnlinks() {
        Id borealis = DistributorTestData.partnerId('BOR-001');
        Id olena = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');
        String chat = MessengerLinkRules.hash('1001');
        List<RestResponse> responses = new List<RestResponse>();

        System.runAs(DistributorTestData.dataAdmin()) {
            String code = MessengerLinkService.issueCodes(new List<Id>{ olena })[0].code;
            responses.add(
                call(
                    'POST',
                    null,
                    JSON.serialize(
                        new Map<String, Object>{
                            'action' => 'redeem',
                            'channel' => 'Telegram',
                            'userHash' => chat,
                            'code' => code
                        }
                    )
                )
            );
            responses.add(call('GET', new Map<String, String>{ 'channel' => 'Telegram', 'userHash' => chat }, null));
            responses.add(
                call(
                    'POST',
                    null,
                    JSON.serialize(
                        new Map<String, Object>{ 'action' => 'unlink', 'channel' => 'Telegram', 'userHash' => chat }
                    )
                )
            );
            responses.add(call('GET', new Map<String, String>{ 'channel' => 'Telegram', 'userHash' => chat }, null));
        }

        Assert.areEqual(200, responses[0].statusCode);
        Map<String, Object> linked = (Map<String, Object>) JSON.deserializeUntyped(
            responses[1].responseBody.toString()
        );
        Assert.areEqual(String.valueOf(olena), linked.get('contactId'));
        Assert.areEqual(String.valueOf(borealis), linked.get('accountId'));
        Assert.areEqual('Olena', linked.get('firstName'));
        Assert.areEqual(200, responses[2].statusCode);
        Assert.areEqual(404, responses[3].statusCode);
    }

    @IsTest
    static void refusesWhatItCannotRead() {
        List<RestResponse> responses = new List<RestResponse>();
        System.runAs(DistributorTestData.dataAdmin()) {
            responses.add(call('POST', null, 'not json'));
            responses.add(call('POST', null, '[1, 2]'));
            responses.add(call('POST', null, '{"action":"drop","channel":"Telegram"}'));
            responses.add(
                call(
                    'GET',
                    new Map<String, String>{ 'channel' => 'Fax', 'userHash' => MessengerLinkRules.hash('1') },
                    null
                )
            );
        }

        Assert.areEqual(400, responses[0].statusCode);
        Assert.areEqual(400, responses[1].statusCode);
        Assert.areEqual(400, responses[2].statusCode);
        Assert.areEqual(400, responses[3].statusCode, 'A channel that is not a picklist value is refused');
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(responses[0].responseBody.toString());
        Assert.areEqual('INVALID_REQUEST', body.get('errorCode'));
    }
}
