/**
 * Compares the stock of one product in the CRM snapshot (Stock_Level__c) with the ERP export in Data Cloud
 * (ERP_Stock_Level__dlm), warehouse by warehouse (D-5, D-51).
 *
 * A term must name exactly one active product: a comparison of several products at once would be too long
 * for the agent to read out.
 *
 * Bulk-safe: two SOQL queries and one Data Cloud query per call, whatever the number of terms.
 */
public with sharing class StockComparisonService {
    @TestVisible
    private static final Integer MAX_LISTED_MATCHES = 5;

    public class ComparisonResult {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public String productCode;
        public String productName;
        public List<WarehouseComparison> warehouses = new List<WarehouseComparison>();
    }

    /** One warehouse; the CRM or the ERP side is null when that source has no row for it. */
    public class WarehouseComparison {
        public String warehouseCode;
        public String warehouseName;
        public Integer crmOnHand;
        public Integer crmAvailable;
        public Integer erpOnHand;
        public Integer erpReserved;
        public Integer erpAvailable;
        public Integer erpIncoming;
        public Date erpNextDelivery;
        public Datetime erpExportedAt;

        /** ERP available minus CRM available; null when one side is missing. */
        public Integer availableDifference() {
            return crmAvailable == null || erpAvailable == null ? null : erpAvailable - crmAvailable;
        }
    }

    /**
     * @param productTerms product code or part of a product name, one per comparison
     * @return one result per term, in the same order
     */
    public static List<ComparisonResult> compare(List<String> productTerms) {
        Set<String> codes = new Set<String>();
        List<String> namePatterns = new List<String>();
        for (String term : productTerms) {
            if (String.isNotBlank(term)) {
                codes.add(term.trim());
                namePatterns.add(ProductMatcher.containsPattern(term));
            }
        }
        List<Product2> candidates = ProductSelector.selectActiveByCodesOrNames(codes, namePatterns);
        List<String> candidateCodes = new List<String>();
        List<String> candidateNames = new List<String>();
        for (Product2 product : candidates) {
            candidateCodes.add(product.ProductCode);
            candidateNames.add(product.Name);
        }

        List<List<Product2>> matchesPerTerm = new List<List<Product2>>();
        Set<Id> productIds = new Set<Id>();
        Set<String> productCodes = new Set<String>();
        for (String term : productTerms) {
            List<Product2> matches = new List<Product2>();
            for (Integer position : ProductMatcher.match(candidateCodes, candidateNames, term)) {
                matches.add(candidates[position]);
            }
            matchesPerTerm.add(matches);
            if (matches.size() == 1) {
                productIds.add(matches[0].Id);
                productCodes.add(matches[0].ProductCode);
            }
        }

        Map<Id, List<Stock_Level__c>> crmByProduct = StockLevelSelector.selectInActiveWarehousesByProduct(productIds);
        Map<String, List<ErpStockSelector.ErpStockRow>> erpByProduct;
        Boolean erpReadable = true;
        try {
            erpByProduct = ErpStockSelector.selectByProductCodes(productCodes);
        } catch (Exception e) {
            // Answered as ERP_STOCK_UNAVAILABLE below; the cause stays in the debug log.
            System.debug(LoggingLevel.ERROR, 'ERP stock query failed: ' + e.getMessage());
            erpReadable = false;
        }

        List<ComparisonResult> results = new List<ComparisonResult>();
        for (Integer i = 0; i < productTerms.size(); i++) {
            String term = productTerms[i];
            List<Product2> matches = matchesPerTerm[i];
            ComparisonResult result = new ComparisonResult();
            results.add(result);

            if (String.isBlank(term)) {
                result.errorCode = 'PRODUCT_REQUIRED';
                result.message = 'Give a product code or part of the product name.';
            } else if (matches.isEmpty()) {
                result.errorCode = 'PRODUCT_NOT_FOUND';
                result.message = 'No active product matches "' + term.trim() + '".';
            } else if (matches.size() > 1) {
                result.errorCode = 'AMBIGUOUS_PRODUCT';
                result.message =
                    '"' +
                    term.trim() +
                    '" matches ' +
                    matches.size() +
                    ' products. Ask for the product code or a more specific name. Matches: ' +
                    labels(matches) +
                    '.';
            } else if (!erpReadable) {
                result.errorCode = 'ERP_STOCK_UNAVAILABLE';
                result.message = 'The ERP stock data cannot be read right now.';
            } else {
                Product2 product = matches[0];
                result.productCode = product.ProductCode;
                result.productName = product.Name;
                result.warehouses = combine(crmByProduct.get(product.Id), erpByProduct.get(product.ProductCode));
                result.success = true;
                result.message = summary(result);
            }
        }
        return results;
    }

    /** One entry per warehouse code found in either source, in code order. */
    private static List<WarehouseComparison> combine(
        List<Stock_Level__c> crmLevels,
        List<ErpStockSelector.ErpStockRow> erpRows
    ) {
        Map<String, WarehouseComparison> byCode = new Map<String, WarehouseComparison>();
        for (Stock_Level__c level : crmLevels == null ? new List<Stock_Level__c>() : crmLevels) {
            WarehouseComparison warehouse = warehouse(byCode, level.Warehouse__r.Code__c);
            warehouse.warehouseName = level.Warehouse__r.Name;
            warehouse.crmOnHand = toInteger(level.Quantity_On_Hand__c);
            warehouse.crmAvailable = toInteger(level.Quantity_Available__c);
        }
        for (ErpStockSelector.ErpStockRow row : erpRows == null ? new List<ErpStockSelector.ErpStockRow>() : erpRows) {
            WarehouseComparison warehouse = warehouse(byCode, row.warehouseCode);
            warehouse.erpOnHand = toInteger(row.onHand);
            warehouse.erpReserved = toInteger(row.reserved);
            warehouse.erpAvailable = toInteger(row.available);
            warehouse.erpIncoming = toInteger(row.incoming);
            warehouse.erpNextDelivery = row.nextDelivery;
            warehouse.erpExportedAt = row.exportedAt;
        }
        List<String> codes = new List<String>(byCode.keySet());
        codes.sort();
        List<WarehouseComparison> warehouses = new List<WarehouseComparison>();
        for (String code : codes) {
            warehouses.add(byCode.get(code));
        }
        return warehouses;
    }

    private static WarehouseComparison warehouse(Map<String, WarehouseComparison> byCode, String code) {
        if (!byCode.containsKey(code)) {
            WarehouseComparison warehouse = new WarehouseComparison();
            warehouse.warehouseCode = code;
            byCode.put(code, warehouse);
        }
        return byCode.get(code);
    }

    private static String summary(ComparisonResult result) {
        Integer differing = 0;
        Integer oneSided = 0;
        for (WarehouseComparison warehouse : result.warehouses) {
            if (warehouse.availableDifference() == null) {
                oneSided++;
            } else if (warehouse.availableDifference() != 0) {
                differing++;
            }
        }
        String subject = result.productName + ' (' + result.productCode + ')';
        if (result.warehouses.isEmpty()) {
            return subject + ' has no stock rows in the CRM or in the ERP export.';
        }
        if (differing == 0 && oneSided == 0) {
            return 'The CRM and the ERP export agree on the available stock of ' + subject + ' in every warehouse.';
        }
        return 'The CRM and the ERP export differ for ' +
            subject +
            ': ' +
            differing +
            ' warehouse(s) with a different available quantity, ' +
            oneSided +
            ' warehouse(s) known to only one source.';
    }

    private static String labels(List<Product2> products) {
        List<String> labels = new List<String>();
        for (Integer i = 0; i < Math.min(products.size(), MAX_LISTED_MATCHES); i++) {
            labels.add(products[i].Name + ' (' + products[i].ProductCode + ')');
        }
        Integer more = products.size() - labels.size();
        return String.join(labels, ', ') + (more > 0 ? ' and ' + more + ' more' : '');
    }

    private static Integer toInteger(Decimal value) {
        return value == null ? null : value.intValue();
    }
}
