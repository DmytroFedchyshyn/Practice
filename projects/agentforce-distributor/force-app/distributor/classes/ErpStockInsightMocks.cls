/**
 * Test mocks for sfsqlquery reads of the calculated insight ERP_Stock_By_Product__cio.
 */
@IsTest
public class ErpStockInsightMocks {
    private static final List<String> COLUMNS = new List<String>{
        'product_code__c',
        'on_hand__c',
        'reserved__c',
        'available__c',
        'incoming__c',
        'warehouse_count__c',
        'empty_warehouse_count__c'
    };

    /** One insight row: product, on hand, reserved, incoming, warehouses, warehouses with none available. */
    public static List<Object> row(
        String productCode,
        Decimal onHand,
        Decimal reserved,
        Decimal incoming,
        Integer warehouses,
        Integer emptyWarehouses
    ) {
        return new List<Object>{
            productCode,
            onHand,
            reserved,
            onHand - reserved,
            incoming,
            warehouses,
            emptyWarehouses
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
