/**
 * All reads of the calculated insight ERP_Stock_By_Product__cio in Data Cloud (D-64): the ERP stock of each product
 * added up over all warehouses.
 *
 * Like ErpStockSelector, it runs as the current user through the default data space; Data Cloud SQL has no
 * WITH USER_MODE. The insight is recalculated only when someone runs it (OQ-6), so its rows can be older than the
 * ERP rows.
 */
public inherited sharing class ErpStockInsightSelector {
    @TestVisible
    private static final String DATA_SPACE = 'default';

    public class ProductStock {
        public String productCode;
        public Decimal onHand;
        public Decimal reserved;
        public Decimal available;
        public Decimal incoming;
        public Decimal warehouseCount;
        public Decimal emptyWarehouseCount;
    }

    /** Every product in the insight, the least available first. The insight has one row per product. */
    public static List<ProductStock> selectAllByAvailable() {
        ConnectApi.QuerySqlInput input = new ConnectApi.QuerySqlInput();
        input.sql =
            'SELECT product_code__c, on_hand__c, reserved__c, available__c, incoming__c, warehouse_count__c, ' +
            'empty_warehouse_count__c FROM ERP_Stock_By_Product__cio ORDER BY available__c, product_code__c';
        List<ProductStock> products = new List<ProductStock>();
        for (sfsqlquery.Row row : sfsqlquery.SqlStatement.create(input, DATA_SPACE).execute()) {
            ProductStock stock = new ProductStock();
            stock.productCode = row.getString('product_code__c');
            stock.onHand = row.getDecimal('on_hand__c');
            stock.reserved = row.getDecimal('reserved__c');
            stock.available = row.getDecimal('available__c');
            stock.incoming = row.getDecimal('incoming__c');
            stock.warehouseCount = row.getDecimal('warehouse_count__c');
            stock.emptyWarehouseCount = row.getDecimal('empty_warehouse_count__c');
            products.add(stock);
        }
        return products;
    }
}
