@IsTest
private class GetSitePartnerActionTest {
    @IsTest
    static void givesTheAccountAndContactOfTheSignedInPartner() {
        Id accountId = fakeId(Account.SObjectType);
        Id contactId = fakeId(Contact.SObjectType);
        SitePartnerService.usersForTest = new Map<Id, User>{
            UserInfo.getUserId() => siteUser(UserInfo.getUserId(), contactId, accountId)
        };

        List<GetSitePartnerAction.Response> responses = GetSitePartnerAction.run(oneRequest());

        Assert.areEqual(1, responses.size());
        Assert.isTrue(responses[0].success);
        Assert.areEqual(String.valueOf(accountId), responses[0].accountId);
        Assert.areEqual(String.valueOf(contactId), responses[0].contactId);
        Assert.isNull(responses[0].errorCode);
    }

    @IsTest
    static void refusesAnInternalUser() {
        List<GetSitePartnerAction.Response> responses = GetSitePartnerAction.run(oneRequest());

        Assert.areEqual(1, responses.size());
        Assert.isFalse(responses[0].success);
        Assert.areEqual('NOT_A_PARTNER_USER', responses[0].errorCode);
        Assert.isNotNull(responses[0].message);
        Assert.isNull(responses[0].accountId);
        Assert.isNull(responses[0].contactId);
    }

    @IsTest
    static void refusesAUserWithAContactButNoAccount() {
        SitePartnerService.usersForTest = new Map<Id, User>{
            UserInfo.getUserId() => siteUser(UserInfo.getUserId(), fakeId(Contact.SObjectType), null)
        };

        Assert.areEqual('NOT_A_PARTNER_USER', GetSitePartnerAction.run(oneRequest())[0].errorCode);
    }

    @IsTest
    static void answersEveryRequestInOrder() {
        List<GetSitePartnerAction.Request> requests = new List<GetSitePartnerAction.Request>();
        for (Integer i = 0; i < 200; i++) {
            requests.add(new GetSitePartnerAction.Request());
        }

        List<GetSitePartnerAction.Response> responses = GetSitePartnerAction.run(requests);

        Assert.areEqual(200, responses.size());
        Assert.areEqual('NOT_A_PARTNER_USER', responses[199].errorCode);
    }

    private static List<GetSitePartnerAction.Request> oneRequest() {
        GetSitePartnerAction.Request request = new GetSitePartnerAction.Request();
        request.channel = 'Portal';
        return new List<GetSitePartnerAction.Request>{ request };
    }

    private static User siteUser(Id userId, Id contactId, Id accountId) {
        return (User) JSON.deserialize(
            JSON.serialize(
                new Map<String, Object>{ 'Id' => userId, 'ContactId' => contactId, 'AccountId' => accountId }
            ),
            User.class
        );
    }

    private static Id fakeId(Schema.SObjectType type) {
        return Id.valueOf(type.getDescribe().getKeyPrefix() + '000000000001');
    }
}
