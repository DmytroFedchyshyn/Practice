@IsTest
private class IssueMessengerCodeActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void issuesACodePerRequestInOrder() {
        IssueMessengerCodeAction.Request known = new IssueMessengerCodeAction.Request();
        known.contactId = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');
        IssueMessengerCodeAction.Request empty = new IssueMessengerCodeAction.Request();

        List<IssueMessengerCodeAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            responses = IssueMessengerCodeAction.run(new List<IssueMessengerCodeAction.Request>{ known, empty });
        }

        Assert.areEqual(2, responses.size());
        Assert.isTrue(responses[0].success);
        Assert.areEqual(MessengerLinkRules.CODE_LENGTH, responses[0].code.length());
        Assert.isTrue(responses[0].message.contains(responses[0].code), responses[0].message);
        Assert.isNotNull(responses[0].expiresAt);
        Assert.isFalse(responses[1].success);
        Assert.isNull(responses[1].code);
    }
}
