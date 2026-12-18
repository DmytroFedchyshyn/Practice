/**
 * Agent action: lists the products that are running out, from the ERP stock insight in Data Cloud (D-65).
 * Thin wrapper over LowStockService. Stock is not partner-specific, so this action does not take an account.
 */
public with sharing class ListLowStockAction {
    public class Request {
        @InvocableVariable(
            label='Threshold'
            description='Optional. The most units available, over all warehouses, that still count as running out, for example 10. Leave empty for the default of 25. A product with an empty warehouse is listed whatever the threshold.'
        )
        public Integer threshold;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the stock overview was read, including when no product is running out.'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false: INVALID_THRESHOLD or STOCK_INSIGHT_UNAVAILABLE.'
        )
        public String errorCode;

        @InvocableVariable(label='Message' description='One sentence that explains the outcome and the threshold used.')
        public String message;

        @InvocableVariable(
            label='Products'
            description='One line per product running out, the least available first: name and code, units available over all warehouses, how many of its warehouses have none, and units incoming.'
        )
        public String products;
    }

    @InvocableMethod(
        label='List Low Stock'
        description='Lists the products that have an empty warehouse or few units available over all warehouses, from the ERP stock overview in Data Cloud.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<Integer> thresholds = new List<Integer>();
        for (Request request : requests) {
            thresholds.add(request.threshold);
        }

        List<Response> responses = new List<Response>();
        for (LowStockService.LowStockResult result : LowStockService.findRunningOut(thresholds)) {
            Response response = new Response();
            response.success = result.success;
            response.errorCode = result.errorCode;
            response.message = result.message;
            List<String> lines = new List<String>();
            for (LowStockService.LowStockProduct product : result.products) {
                lines.add(format(product));
            }
            response.products = String.join(lines, '\n');
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(LowStockService.LowStockProduct product) {
        String name = product.productName == null
            ? product.productCode
            : product.productName + ' (' + product.productCode + ')';
        return name +
            ': ' +
            product.available +
            ' available; ' +
            product.emptyWarehouseCount +
            ' of ' +
            product.warehouseCount +
            ' warehouse(s) with none; ' +
            product.incoming +
            ' incoming.';
    }
}
