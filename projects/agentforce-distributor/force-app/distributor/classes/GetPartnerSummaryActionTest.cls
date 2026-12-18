@IsTest
private class GetPartnerSummaryActionTest {
    private static final Id BOREALIS = '001000000000001AAA';

    private static GetPartnerSummaryAction.Request request(Id accountId) {
        GetPartnerSummaryAction.Request request = new GetPartnerSummaryAction.Request();
        request.accountId = accountId;
        return request;
    }

    @IsTest
    static void answersOneResponsePerRequestInOrder() {
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.row(BOREALIS, 13, 16093.05, 1, 1, 0, 1) }
        );

        List<GetPartnerSummaryAction.Response> responses = GetPartnerSummaryAction.run(
            new List<GetPartnerSummaryAction.Request>{ request(BOREALIS), request(null) }
        );

        Assert.areEqual(2, responses.size());
        Assert.isTrue(responses[0].success, responses[0].message);
        Assert.areEqual(
            'Activated orders: 13, total 16093.05, average 1237.93; last order about 1 day(s) ago. ' +
            'Return requests: 2 (1 approved, 0 rejected, 1 still open), 15 per 100 orders.',
            responses[0].summary
        );
        Assert.isFalse(responses[1].success);
        Assert.areEqual('MISSING_ACCOUNT', responses[1].errorCode);
        Assert.areEqual('', responses[1].summary);
    }
}
