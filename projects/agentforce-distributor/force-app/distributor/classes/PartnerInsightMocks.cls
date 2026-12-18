/**
 * Test mocks for sfsqlquery reads of the partner insights (PartnerInsightSelector).
 */
@IsTest
public class PartnerInsightMocks {
    private static final List<String> COLUMNS = new List<String>{
        'account_id__c',
        'order_count__c',
        'order_amount__c',
        'average_order_amount__c',
        'days_since_last_order__c',
        'return_count__c',
        'returned_quantity__c',
        'approved_count__c',
        'rejected_count__c',
        'open_count__c'
    };

    /** One joined row: account, orders, amount, days since the last order, returns approved / rejected / open. */
    public static List<Object> row(
        Id accountId,
        Integer orders,
        Decimal amount,
        Integer daysSinceLastOrder,
        Integer approved,
        Integer rejected,
        Integer open
    ) {
        Integer returns = approved + rejected + open;
        return new List<Object>{
            String.valueOf(accountId),
            orders,
            amount,
            amount / orders,
            daysSinceLastOrder,
            returns,
            returns,
            approved,
            rejected,
            open
        };
    }

    /** One joined row of an account with orders and no return request: the return columns are null. */
    public static List<Object> rowWithoutReturns(
        Id accountId,
        Integer orders,
        Decimal amount,
        Integer daysSinceLastOrder
    ) {
        return new List<Object>{
            String.valueOf(accountId),
            orders,
            amount,
            amount / orders,
            daysSinceLastOrder,
            null,
            null,
            null,
            null,
            null
        };
    }

    /** Makes the next sfsqlquery call in this test return the given rows. */
    public static void mockSqlRows(List<List<Object>> rows) {
        sfsqlquery.SqlTester.clearMocks();
        List<ConnectApi.QuerySqlMetadataItem> metadata = new List<ConnectApi.QuerySqlMetadataItem>();
        for (Integer i = 0; i < COLUMNS.size(); i++) {
            ConnectApi.QuerySqlMetadataItem column = new ConnectApi.QuerySqlMetadataItem();
            column.name = COLUMNS[i];
            column.type = i == 0 ? ConnectApi.TypeEnum.VARCHAR : ConnectApi.TypeEnum.DOUBLE;
            metadata.add(column);
        }
        sfsqlquery.SqlTester.setMockMetadata(metadata);
        List<ConnectApi.QuerySqlRow> mockRows = new List<ConnectApi.QuerySqlRow>();
        for (List<Object> values : rows) {
            ConnectApi.QuerySqlRow mockRow = new ConnectApi.QuerySqlRow();
            mockRow.row = values;
            mockRows.add(mockRow);
        }
        sfsqlquery.SqlTester.setMockRows(mockRows);
    }
}
