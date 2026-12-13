/**
 * Agent action: compares a product's stock in the CRM with the ERP export in Data Cloud, per warehouse.
 * Thin wrapper over StockComparisonService. Stock is not partner-specific, so this action does not take an account.
 */
public with sharing class CompareStockSourcesAction {
    public class Request {
        @InvocableVariable(
            label='Product'
            description='Product code, for example DST-1003, or one keyword of the product name in the singular, for example hammer. It must name exactly one product.'
            required=true
        )
        public String product;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the product was found and both sources were read, even when they disagree.'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false: PRODUCT_REQUIRED, PRODUCT_NOT_FOUND, AMBIGUOUS_PRODUCT or ERP_STOCK_UNAVAILABLE.'
        )
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One sentence: whether the CRM and the ERP export agree. On AMBIGUOUS_PRODUCT it lists the matching products.'
        )
        public String message;

        @InvocableVariable(
            label='Comparison'
            description='One line per warehouse: CRM available and on hand, ERP available, reserved, on hand and incoming with the next delivery date, the difference in available units (ERP minus CRM), and when the ERP export was taken.'
        )
        public String comparison;
    }

    @InvocableMethod(
        label='Compare Stock Sources'
        description='Compares the stock of one product in the CRM with the ERP export in Data Cloud, warehouse by warehouse, and shows where they differ.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<String> terms = new List<String>();
        for (Request request : requests) {
            terms.add(request.product);
        }

        List<Response> responses = new List<Response>();
        for (StockComparisonService.ComparisonResult result : StockComparisonService.compare(terms)) {
            Response response = new Response();
            response.success = result.success;
            response.errorCode = result.errorCode;
            response.message = result.message;
            List<String> lines = new List<String>();
            for (StockComparisonService.WarehouseComparison warehouse : result.warehouses) {
                lines.add(format(warehouse));
            }
            response.comparison = String.join(lines, '\n');
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(StockComparisonService.WarehouseComparison warehouse) {
        String name = warehouse.warehouseName == null
            ? warehouse.warehouseCode
            : warehouse.warehouseName + ' (' + warehouse.warehouseCode + ')';
        String crm = warehouse.crmAvailable == null
            ? 'CRM: no row'
            : 'CRM: ' + warehouse.crmAvailable + ' available of ' + warehouse.crmOnHand + ' on hand';
        String erp;
        if (warehouse.erpAvailable == null) {
            erp = 'ERP: no row';
        } else {
            erp =
                'ERP: ' +
                warehouse.erpAvailable +
                ' available of ' +
                warehouse.erpOnHand +
                ' on hand, ' +
                warehouse.erpReserved +
                ' reserved, ' +
                warehouse.erpIncoming +
                ' incoming' +
                (warehouse.erpNextDelivery == null ? '' : ' by ' + String.valueOf(warehouse.erpNextDelivery)) +
                (warehouse.erpExportedAt == null
                    ? ''
                    : ' (export of ' + warehouse.erpExportedAt.formatGmt('yyyy-MM-dd HH:mm') + ' UTC)');
        }
        Integer difference = warehouse.availableDifference();
        String delta = difference == null
            ? 'difference unknown'
            : 'difference ' + (difference > 0 ? '+' : '') + difference;
        return name + ': ' + crm + '; ' + erp + '; ' + delta + '.';
    }
}
