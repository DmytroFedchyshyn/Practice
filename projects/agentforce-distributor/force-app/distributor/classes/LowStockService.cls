/**
 * Finds the products that are running out, from the calculated insight ERP_Stock_By_Product__cio (D-64, D-65).
 *
 * A product is running out when at least one warehouse has none available, or when all warehouses together have
 * no more than the threshold available. The threshold is the partner's, or DEFAULT_THRESHOLD.
 *
 * Bulk-safe: one Data Cloud query and one SOQL query per call, whatever the number of requests.
 */
public with sharing class LowStockService {
    @TestVisible
    private static final Integer DEFAULT_THRESHOLD = 25;

    public class LowStockResult {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public Integer threshold;
        public List<LowStockProduct> products = new List<LowStockProduct>();
    }

    public class LowStockProduct {
        public String productCode;
        public String productName;
        public Integer available;
        public Integer incoming;
        public Integer warehouseCount;
        public Integer emptyWarehouseCount;
    }

    /**
     * @param thresholds the most units available that still count as running out, one per request; null for the default
     * @return one result per threshold, in the same order
     */
    public static List<LowStockResult> findRunningOut(List<Integer> thresholds) {
        List<ErpStockInsightSelector.ProductStock> stock;
        Boolean readable = true;
        try {
            stock = ErpStockInsightSelector.selectAllByAvailable();
        } catch (Exception e) {
            // Answered as STOCK_INSIGHT_UNAVAILABLE below; the cause stays in the debug log.
            System.debug(LoggingLevel.ERROR, 'Stock insight query failed: ' + e.getMessage());
            readable = false;
            stock = new List<ErpStockInsightSelector.ProductStock>();
        }
        Map<String, String> names = productNames(stock);

        List<LowStockResult> results = new List<LowStockResult>();
        for (Integer requested : thresholds) {
            LowStockResult result = new LowStockResult();
            results.add(result);
            result.threshold = requested == null ? DEFAULT_THRESHOLD : requested;
            if (result.threshold < 0) {
                result.errorCode = 'INVALID_THRESHOLD';
                result.message = 'The threshold must be zero or more units.';
            } else if (!readable) {
                result.errorCode = 'STOCK_INSIGHT_UNAVAILABLE';
                result.message = 'The stock overview cannot be read right now.';
            } else {
                for (ErpStockInsightSelector.ProductStock row : stock) {
                    if (isRunningOut(row, result.threshold)) {
                        result.products.add(product(row, names.get(row.productCode)));
                    }
                }
                result.success = true;
                result.message = result.products.isEmpty()
                    ? 'No product has an empty warehouse or ' + result.threshold + ' or fewer units available.'
                    : result.products.size() +
                      ' product(s) have an empty warehouse or ' +
                      result.threshold +
                      ' or fewer units available, the least available first.';
            }
        }
        return results;
    }

    @TestVisible
    private static Boolean isRunningOut(ErpStockInsightSelector.ProductStock row, Integer threshold) {
        return (row.emptyWarehouseCount != null && row.emptyWarehouseCount > 0) ||
            (row.available != null &&
            row.available <= threshold);
    }

    /** Active product names by code, for the codes in the insight; a code without an active product keeps no name. */
    private static Map<String, String> productNames(List<ErpStockInsightSelector.ProductStock> stock) {
        Set<String> codes = new Set<String>();
        for (ErpStockInsightSelector.ProductStock row : stock) {
            codes.add(row.productCode);
        }
        Map<String, String> names = new Map<String, String>();
        for (Product2 product : ProductSelector.selectActiveByCodesOrNames(codes, new List<String>())) {
            names.put(product.ProductCode, product.Name);
        }
        return names;
    }

    private static LowStockProduct product(ErpStockInsightSelector.ProductStock row, String name) {
        LowStockProduct product = new LowStockProduct();
        product.productCode = row.productCode;
        product.productName = name;
        product.available = toInteger(row.available);
        product.incoming = toInteger(row.incoming);
        product.warehouseCount = toInteger(row.warehouseCount);
        product.emptyWarehouseCount = toInteger(row.emptyWarehouseCount);
        return product;
    }

    private static Integer toInteger(Decimal value) {
        return value == null ? null : value.intValue();
    }
}
