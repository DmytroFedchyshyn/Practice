/**
 * Test mocks for Data Cloud queries of ERP_Stock_Level__dlm: the sfsqlquery results through sfsqlquery.SqlTester,
 * and a ConnectApi.CdpQuery output built by hand.
 */
@IsTest
public class ErpStockMocks {
    private static final List<String> COLUMNS = new List<String>{
        'product_code__c',
        'warehouse_code__c',
        'quantity_on_hand__c',
        'quantity_reserved__c',
        'quantity_available__c',
        'quantity_incoming__c',
        'next_delivery_date__c',
        'exported_at__c'
    };

    /** One ERP row: product, warehouse, on hand, reserved, incoming, next delivery (or null). */
    public static List<Object> row(
        String productCode,
        String warehouseCode,
        Decimal onHand,
        Decimal reserved,
        Decimal incoming,
        Date nextDelivery
    ) {
        return new List<Object>{
            productCode,
            warehouseCode,
            onHand,
            reserved,
            onHand - reserved,
            incoming,
            nextDelivery == null ? null : String.valueOf(nextDelivery),
            '2026-11-25T06:00:00.000Z'
        };
    }

    /** Makes the next sfsqlquery call in this test return the given rows. */
    public static void mockSqlRows(List<List<Object>> rows) {
        sfsqlquery.SqlTester.clearMocks();
        List<ConnectApi.QuerySqlMetadataItem> metadata = new List<ConnectApi.QuerySqlMetadataItem>();
        List<ConnectApi.TypeEnum> types = new List<ConnectApi.TypeEnum>{
            ConnectApi.TypeEnum.VARCHAR,
            ConnectApi.TypeEnum.VARCHAR,
            ConnectApi.TypeEnum.DOUBLE,
            ConnectApi.TypeEnum.DOUBLE,
            ConnectApi.TypeEnum.DOUBLE,
            ConnectApi.TypeEnum.DOUBLE,
            ConnectApi.TypeEnum.DATE,
            ConnectApi.TypeEnum.TIMESTAMPTZ
        };
        for (Integer i = 0; i < COLUMNS.size(); i++) {
            ConnectApi.QuerySqlMetadataItem column = new ConnectApi.QuerySqlMetadataItem();
            column.name = COLUMNS[i];
            column.type = types[i];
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

    /** The output queryAnsiSqlV2 would return for the given rows. */
    public static ConnectApi.CdpQueryOutputV2 cdpQueryOutput(List<List<Object>> rows) {
        ConnectApi.CdpQueryOutputV2 output = new ConnectApi.CdpQueryOutputV2();
        output.metadata = new Map<String, ConnectApi.CdpQueryMetadataItem>();
        for (Integer i = 0; i < COLUMNS.size(); i++) {
            ConnectApi.CdpQueryMetadataItem column = new ConnectApi.CdpQueryMetadataItem();
            column.placeInOrder = i;
            output.metadata.put(COLUMNS[i], column);
        }
        output.data = new List<ConnectApi.CdpQueryV2Row>();
        for (List<Object> values : rows) {
            ConnectApi.CdpQueryV2Row row = new ConnectApi.CdpQueryV2Row();
            row.rowData = values;
            output.data.add(row);
        }
        return output;
    }
}
