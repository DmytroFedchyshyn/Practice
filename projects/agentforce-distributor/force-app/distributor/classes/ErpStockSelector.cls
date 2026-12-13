/**
 * All reads of the ERP stock data model object ERP_Stock_Level__dlm in Data Cloud.
 *
 * Data Cloud SQL is not SOQL: there is no WITH USER_MODE. Both APIs below run as the current user, who reaches
 * the object through a data space on a permission set (D-53) and the data governance policies.
 *
 * Two ways to the same rows, kept side by side to compare them (D-55):
 * - selectByProductCodes uses the sfsqlquery namespace, which Salesforce recommends for new development; the
 *   product codes go in as SQL parameters, never into the SQL text.
 * - selectByProductCodesWithCdpQuery uses ConnectApi.CdpQuery.queryAnsiSqlV2, kept by Salesforce for backward
 *   compatibility. Its input takes SQL text only, so the codes are checked against PRODUCT_CODE_FORMAT before
 *   they are written into the text.
 */
public inherited sharing class ErpStockSelector {
    @TestVisible
    private static final String DATA_SPACE = 'default';

    private static final String COLUMNS =
        'product_code__c, warehouse_code__c, quantity_on_hand__c, quantity_reserved__c, quantity_available__c, ' +
        'quantity_incoming__c, next_delivery_date__c, exported_at__c';

    /** Product codes as the seed and the ERP export write them, for example DST-1001. */
    private static final Pattern PRODUCT_CODE_FORMAT = Pattern.compile('[A-Z]{3}-[0-9]{4}');

    public class ErpStockRow {
        public String productCode;
        public String warehouseCode;
        public Decimal onHand;
        public Decimal reserved;
        public Decimal available;
        public Decimal incoming;
        public Date nextDelivery;
        public Datetime exportedAt;
    }

    /** ERP stock rows of the given products, grouped by product code, warehouses in code order. */
    public static Map<String, List<ErpStockRow>> selectByProductCodes(Set<String> productCodes) {
        Map<String, List<ErpStockRow>> byProduct = new Map<String, List<ErpStockRow>>();
        if (productCodes.isEmpty()) {
            return byProduct;
        }
        List<String> placeholders = new List<String>();
        ConnectApi.QuerySqlInput input = new ConnectApi.QuerySqlInput();
        input.sqlParameters = new List<ConnectApi.QuerySqlParameterItem>();
        Integer i = 0;
        for (String code : productCodes) {
            ConnectApi.QuerySqlParameterItem parameter = new ConnectApi.QuerySqlParameterItem();
            parameter.name = 'code' + i;
            parameter.type = ConnectApi.TypeEnum.VARCHAR;
            parameter.value = code;
            input.sqlParameters.add(parameter);
            placeholders.add(':code' + i);
            i++;
        }
        input.sql =
            'SELECT ' +
            COLUMNS +
            ' FROM ERP_Stock_Level__dlm WHERE product_code__c IN (' +
            String.join(placeholders, ', ') +
            ') ORDER BY product_code__c, warehouse_code__c';

        for (sfsqlquery.Row row : sfsqlquery.SqlStatement.create(input, DATA_SPACE).execute()) {
            ErpStockRow stock = new ErpStockRow();
            stock.productCode = row.getString('product_code__c');
            stock.warehouseCode = row.getString('warehouse_code__c');
            stock.onHand = row.getDecimal('quantity_on_hand__c');
            stock.reserved = row.getDecimal('quantity_reserved__c');
            stock.available = row.getDecimal('quantity_available__c');
            stock.incoming = row.getDecimal('quantity_incoming__c');
            stock.nextDelivery = row.getDate('next_delivery_date__c');
            stock.exportedAt = row.getDateTime('exported_at__c');
            add(byProduct, stock);
        }
        return byProduct;
    }

    /** The same rows through ConnectApi.CdpQuery, for the comparison of the two APIs. */
    public static Map<String, List<ErpStockRow>> selectByProductCodesWithCdpQuery(Set<String> productCodes) {
        if (productCodes.isEmpty()) {
            return new Map<String, List<ErpStockRow>>();
        }
        ConnectApi.CdpQueryInput input = new ConnectApi.CdpQueryInput();
        input.sql =
            'SELECT ' +
            COLUMNS +
            ' FROM ERP_Stock_Level__dlm WHERE product_code__c IN (' +
            quotedCodes(productCodes) +
            ') ORDER BY product_code__c, warehouse_code__c';
        return fromCdpQuery(ConnectApi.CdpQuery.queryAnsiSqlV2(input, DATA_SPACE));
    }

    /** Codes as SQL string literals; a code of any other shape is refused, so no text reaches the SQL unchecked. */
    @TestVisible
    private static String quotedCodes(Set<String> productCodes) {
        List<String> literals = new List<String>();
        for (String code : productCodes) {
            if (code == null || !PRODUCT_CODE_FORMAT.matcher(code).matches()) {
                throw new IllegalArgumentException('Not a product code: ' + code);
            }
            literals.add('\'' + code + '\'');
        }
        return String.join(literals, ', ');
    }

    /** Maps the untyped rows of queryAnsiSqlV2 by the column positions in its metadata. */
    @TestVisible
    private static Map<String, List<ErpStockRow>> fromCdpQuery(ConnectApi.CdpQueryOutputV2 output) {
        Map<String, List<ErpStockRow>> byProduct = new Map<String, List<ErpStockRow>>();
        if (output.data == null) {
            return byProduct;
        }
        Map<String, Integer> position = new Map<String, Integer>();
        for (String column : output.metadata.keySet()) {
            position.put(column, output.metadata.get(column).placeInOrder);
        }
        for (ConnectApi.CdpQueryV2Row row : output.data) {
            List<Object> values = row.rowData;
            ErpStockRow stock = new ErpStockRow();
            stock.productCode = (String) values[position.get('product_code__c')];
            stock.warehouseCode = (String) values[position.get('warehouse_code__c')];
            stock.onHand = toDecimal(values[position.get('quantity_on_hand__c')]);
            stock.reserved = toDecimal(values[position.get('quantity_reserved__c')]);
            stock.available = toDecimal(values[position.get('quantity_available__c')]);
            stock.incoming = toDecimal(values[position.get('quantity_incoming__c')]);
            stock.nextDelivery = toDate(values[position.get('next_delivery_date__c')]);
            stock.exportedAt = toDatetime(values[position.get('exported_at__c')]);
            add(byProduct, stock);
        }
        return byProduct;
    }

    private static void add(Map<String, List<ErpStockRow>> byProduct, ErpStockRow stock) {
        if (!byProduct.containsKey(stock.productCode)) {
            byProduct.put(stock.productCode, new List<ErpStockRow>());
        }
        byProduct.get(stock.productCode).add(stock);
    }

    private static Decimal toDecimal(Object value) {
        return value == null ? null : Decimal.valueOf(String.valueOf(value));
    }

    private static Date toDate(Object value) {
        return value == null ? null : Date.valueOf(String.valueOf(value).left(10));
    }

    /**
     * queryAnsiSqlV2 returns datetimes as text in UTC, for example 2026-11-25 06:00:00.000 UTC; ISO 8601 text
     * (2026-11-25T06:00:00.000Z) is read the same way.
     */
    private static Datetime toDatetime(Object value) {
        return value == null ? null : Datetime.valueOfGmt(String.valueOf(value).replace('T', ' ').left(19));
    }
}
