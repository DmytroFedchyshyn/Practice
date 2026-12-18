/**
 * The insight rows come from sfsqlquery.SqlTester mocks; the account IDs are made up, since nothing is read from
 * the CRM.
 */
@IsTest
private class PartnerSummaryServiceTest {
    private static final Id BOREALIS = '001000000000001AAA';
    private static final Id KESTREL = '001000000000002AAA';
    private static final Id NEW_PARTNER = '001000000000003AAA';

    @IsTest
    static void sumsUpOrdersAndReturnsOfEachPartner() {
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{
                PartnerInsightMocks.row(BOREALIS, 13, 16093.05, 1, 1, 0, 1),
                PartnerInsightMocks.row(KESTREL, 7, 6940.75, 2, 1, 1, 1)
            }
        );

        List<PartnerSummaryService.SummaryResult> results = PartnerSummaryService.getSummaries(
            new List<Id>{ KESTREL, BOREALIS }
        );

        Assert.areEqual(2, results.size());
        PartnerSummaryService.SummaryResult kestrel = results[0];
        Assert.isTrue(kestrel.success, kestrel.message);
        Assert.areEqual(7, kestrel.orderCount);
        Assert.areEqual(6940.75, kestrel.orderAmount);
        Assert.areEqual(991.54, kestrel.averageOrderAmount);
        Assert.areEqual(2, kestrel.daysSinceLastOrder);
        Assert.areEqual(3, kestrel.returnCount);
        Assert.areEqual(43, kestrel.returnRatePercent, '3 returns on 7 orders');
        Assert.areEqual(15, results[1].returnRatePercent, '2 returns on 13 orders');
        Assert.areEqual(1, results[1].openCount);
    }

    @IsTest
    static void countsNoReturnsAsZero() {
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.rowWithoutReturns(BOREALIS, 4, 400, 10) }
        );

        PartnerSummaryService.SummaryResult result = PartnerSummaryService.getSummaries(new List<Id>{ BOREALIS })[0];

        Assert.isTrue(result.success, result.message);
        Assert.areEqual(0, result.returnCount);
        Assert.areEqual(0, result.returnRatePercent);
    }

    @IsTest
    static void answersAPartnerWithoutOrdersAsSuccess() {
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.row(BOREALIS, 13, 16093.05, 1, 1, 0, 1) }
        );

        PartnerSummaryService.SummaryResult result = PartnerSummaryService.getSummaries(new List<Id>{ NEW_PARTNER })[0];

        Assert.isTrue(result.success);
        Assert.isFalse(result.hasOrders);
        Assert.isNull(result.orderCount, 'another partner\'s row is never used');
    }

    @IsTest
    static void refusesARequestWithoutAccount() {
        PartnerInsightMocks.mockSqlRows(new List<List<Object>>());

        PartnerSummaryService.SummaryResult result = PartnerSummaryService.getSummaries(new List<Id>{ null })[0];

        Assert.isFalse(result.success);
        Assert.areEqual('MISSING_ACCOUNT', result.errorCode);
    }

    @IsTest
    static void answersUnavailableWhenTheInsightCannotBeRead() {
        // A row whose account is not an ID makes the read fail, as any error of the Data Cloud query would.
        List<Object> broken = PartnerInsightMocks.row(BOREALIS, 1, 10, 1, 0, 0, 0);
        broken[0] = 'not an id';
        PartnerInsightMocks.mockSqlRows(new List<List<Object>>{ broken });

        PartnerSummaryService.SummaryResult result = PartnerSummaryService.getSummaries(new List<Id>{ BOREALIS })[0];

        Assert.isFalse(result.success);
        Assert.areEqual('PARTNER_INSIGHT_UNAVAILABLE', result.errorCode);
    }

    @IsTest
    static void leavesTheRateEmptyWithoutOrders() {
        Assert.isNull(PartnerSummaryService.returnRatePercent(0, 0));
    }
}
