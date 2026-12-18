@IsTest
private class PartnerInsightSelectorTest {
    private static final Id BOREALIS = '001000000000001AAA';
    private static final Id KESTREL = '001000000000002AAA';

    @IsTest
    static void readsTypedRowsByAccount() {
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{
                PartnerInsightMocks.row(BOREALIS, 13, 16093.05, 1, 1, 0, 1),
                PartnerInsightMocks.rowWithoutReturns(KESTREL, 7, 6940.75, 3)
            }
        );

        Map<Id, PartnerInsightSelector.PartnerSummaryRow> rows = PartnerInsightSelector.selectByAccountIds(
            new Set<Id>{ BOREALIS, KESTREL }
        );

        Assert.areEqual(2, rows.size());
        Assert.areEqual(13, rows.get(BOREALIS).orderCount);
        Assert.areEqual(16093.05, rows.get(BOREALIS).orderAmount);
        Assert.areEqual(1, rows.get(BOREALIS).daysSinceLastOrder);
        Assert.areEqual(2, rows.get(BOREALIS).returnCount);
        Assert.areEqual(1, rows.get(BOREALIS).openCount);
        Assert.isNull(rows.get(KESTREL).returnCount, 'no return request: the left join gives nulls');
    }

    @IsTest
    static void readsNothingForNoAccounts() {
        Assert.isTrue(PartnerInsightSelector.selectByAccountIds(new Set<Id>()).isEmpty());
    }
}
