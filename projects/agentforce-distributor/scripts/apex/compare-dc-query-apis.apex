// Reads the same ERP stock rows through both Data Cloud query APIs and prints them side by side (D-55).
// Read-only: it queries ERP_Stock_Level__dlm and Stock_Level__c and writes nothing.
//   sf apex run --file scripts/apex/compare-dc-query-apis.apex --target-org agentforce-dev
Set<String> codes = new Set<String>{ 'DST-1003', 'DST-2002' };

Long start = System.currentTimeMillis();
Map<String, List<ErpStockSelector.ErpStockRow>> viaSfsqlquery = ErpStockSelector.selectByProductCodes(codes);
Long sfsqlqueryMs = System.currentTimeMillis() - start;

start = System.currentTimeMillis();
Map<String, List<ErpStockSelector.ErpStockRow>> viaCdpQuery = ErpStockSelector.selectByProductCodesWithCdpQuery(codes);
Long cdpQueryMs = System.currentTimeMillis() - start;

System.debug(LoggingLevel.ERROR, 'sfsqlquery: ' + sfsqlqueryMs + ' ms, ' + JSON.serialize(viaSfsqlquery));
System.debug(LoggingLevel.ERROR, 'CdpQuery:   ' + cdpQueryMs + ' ms, ' + JSON.serialize(viaCdpQuery));
System.debug(
    LoggingLevel.ERROR,
    'Same rows: ' + (JSON.serialize(viaSfsqlquery) == JSON.serialize(viaCdpQuery))
);

for (StockComparisonService.ComparisonResult result : StockComparisonService.compare(new List<String>(codes))) {
    System.debug(LoggingLevel.ERROR, result.message);
    for (StockComparisonService.WarehouseComparison warehouse : result.warehouses) {
        System.debug(LoggingLevel.ERROR, '  ' + JSON.serialize(warehouse));
    }
}
