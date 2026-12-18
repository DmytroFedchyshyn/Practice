/**
 * Places a partner's order in the ERP in two steps (D-69). Without confirmation it only simulates: the ERP prices
 * the lines and checks credit, and nothing is created, so the partner sees the total before agreeing. With
 * confirmation it creates the order, keyed by the partner's purchase order number, so asking twice never orders twice.
 *
 * The partner code comes from the partner's own account in user mode; products are matched in user mode as the
 * stock actions do. Nothing is written in Salesforce: the ERP is the system of record for the order.
 *
 * Bulk-safe for queries: two queries whatever the number of requests; one callout per request.
 */
public with sharing class ErpOrderService {
    public static final String SIMULATED = 'SIMULATED';
    public static final String CREATED = 'CREATED';
    public static final String ALREADY_CREATED = 'ALREADY_CREATED';

    public class OrderInput {
        public Id accountId;
        public String purchaseOrder;
        public String lines;
        public Boolean confirmed;

        public OrderInput(Id accountId, String purchaseOrder, String lines, Boolean confirmed) {
            this.accountId = accountId;
            this.purchaseOrder = purchaseOrder;
            this.lines = lines;
            this.confirmed = confirmed == true;
        }
    }

    public class OrderOutcome {
        public Boolean success = false;
        public String errorCode;
        public String message;
        /** SIMULATED, CREATED or ALREADY_CREATED when Success is true. */
        public String status;
        public String orderNumber;
        public String purchaseOrder;
        public String currencyCode;
        public Decimal totalAmount;
        public Decimal availableAfterOrder;
        public List<SummaryLine> lines = new List<SummaryLine>();
    }

    public class SummaryLine {
        public String productCode;
        public String productName;
        public Integer quantity;
        public Decimal unitPrice;
        public Decimal lineAmount;
    }

    /** One input before it goes to the ERP: what was resolved, or the outcome that already refuses it. */
    private class Draft {
        OrderInput input;
        OrderOutcome refusal;
        String purchaseOrder;
        ErpOrderRules.ParsedLines parsed;
        ErpClient.OrderRequest request;
    }

    public static List<OrderOutcome> placeOrders(List<OrderInput> inputs) {
        List<Draft> drafts = new List<Draft>();
        Set<Id> accountIds = new Set<Id>();
        Set<String> codes = new Set<String>();
        List<String> namePatterns = new List<String>();
        for (OrderInput input : inputs) {
            Draft draft = check(input);
            drafts.add(draft);
            if (draft.refusal != null) {
                continue;
            }
            accountIds.add(input.accountId);
            for (ErpOrderRules.ParsedLine line : draft.parsed.lines) {
                codes.add(line.product.toUpperCase());
                namePatterns.add(ProductMatcher.containsPattern(line.product));
            }
        }

        Map<Id, Account> accounts = AccountSelector.selectPartnerCodesByIds(accountIds);
        List<Product2> candidates = ProductSelector.selectActiveByCodesOrNames(codes, namePatterns);
        List<String> candidateCodes = new List<String>();
        List<String> candidateNames = new List<String>();
        Map<String, String> nameByCode = new Map<String, String>();
        for (Product2 product : candidates) {
            candidateCodes.add(product.ProductCode);
            candidateNames.add(product.Name);
            nameByCode.put(product.ProductCode, product.Name);
        }

        List<OrderOutcome> outcomes = new List<OrderOutcome>();
        for (Draft draft : drafts) {
            if (draft.refusal == null) {
                resolve(draft, accounts, candidateCodes, candidateNames);
            }
            outcomes.add(draft.refusal != null ? draft.refusal : send(draft, nameByCode));
        }
        return outcomes;
    }

    private static Draft check(OrderInput input) {
        Draft draft = new Draft();
        draft.input = input;
        if (input.accountId == null) {
            draft.refusal = failure('MISSING_ACCOUNT', 'I could not tell which partner account you are ordering for.');
            return draft;
        }
        draft.purchaseOrder = ErpOrderRules.normalizePurchaseOrder(input.purchaseOrder);
        if (draft.purchaseOrder == null) {
            draft.refusal = failure(
                'PURCHASE_ORDER_REQUIRED',
                'Please give your purchase order number (up to ' +
                    ErpOrderRules.MAX_PURCHASE_ORDER_LENGTH +
                    ' letters, digits, spaces, dots, slashes, dashes or underscores); it keeps the order from being placed twice.'
            );
            return draft;
        }
        draft.parsed = ErpOrderRules.parseLines(input.lines);
        if (draft.parsed.errorCode != null) {
            draft.refusal = failure(draft.parsed.errorCode, draft.parsed.message);
        }
        return draft;
    }

    /** Partner code and products; sets the refusal when one is missing or a product is ambiguous. */
    private static void resolve(
        Draft draft,
        Map<Id, Account> accounts,
        List<String> candidateCodes,
        List<String> candidateNames
    ) {
        Account account = accounts.get(draft.input.accountId);
        if (account == null || String.isBlank(account.Partner_Code__c)) {
            draft.refusal = failure('PARTNER_NOT_FOUND', 'I found no ERP customer for your account.');
            return;
        }

        // Quantities per product code, in the order the partner named them; a product named twice is one line.
        Map<String, Integer> quantityByCode = new Map<String, Integer>();
        for (ErpOrderRules.ParsedLine line : draft.parsed.lines) {
            List<Integer> positions = ProductMatcher.match(candidateCodes, candidateNames, line.product);
            if (positions.isEmpty()) {
                draft.refusal = failure('PRODUCT_NOT_FOUND', 'I found no product for "' + line.product + '".');
                return;
            }
            if (positions.size() > 1) {
                List<String> options = new List<String>();
                for (Integer position : positions) {
                    options.add(candidateNames[position] + ' (' + candidateCodes[position] + ')');
                }
                draft.refusal = failure(
                    'AMBIGUOUS_PRODUCT',
                    '"' + line.product + '" matches ' + String.join(options, ', ') + '; which one do you mean?'
                );
                return;
            }
            String code = candidateCodes[positions[0]];
            Integer quantity = (quantityByCode.containsKey(code) ? quantityByCode.get(code) : 0) + line.quantity;
            if (quantity > ErpOrderRules.MAX_QUANTITY) {
                draft.refusal = failure(
                    'INVALID_QUANTITY',
                    'Each quantity must be a whole number from 1 to ' + ErpOrderRules.MAX_QUANTITY + '.'
                );
                return;
            }
            quantityByCode.put(code, quantity);
        }

        draft.request = new ErpClient.OrderRequest();
        draft.request.partnerCode = account.Partner_Code__c;
        draft.request.customerReference = draft.purchaseOrder;
        for (String code : quantityByCode.keySet()) {
            draft.request.lines.add(new ErpClient.OrderLine(code, quantityByCode.get(code)));
        }
    }

    private static OrderOutcome send(Draft draft, Map<String, String> nameByCode) {
        Boolean confirmed = draft.input.confirmed;
        ErpClient.OrderResult result = confirmed
            ? ErpClient.createOrder(
                  draft.request,
                  ErpOrderRules.idempotencyKey(draft.request.partnerCode, draft.purchaseOrder)
              )
            : ErpClient.simulateOrder(draft.request);
        if (!result.success) {
            return refusalFor(result, draft.purchaseOrder, confirmed);
        }

        OrderOutcome outcome = new OrderOutcome();
        outcome.success = true;
        outcome.purchaseOrder = draft.purchaseOrder;
        outcome.orderNumber = result.orderNumber;
        outcome.currencyCode = result.currencyCode;
        outcome.totalAmount = result.totalAmount;
        outcome.availableAfterOrder = result.availableAfterOrder;
        for (ErpClient.OrderLine priced : result.lines) {
            SummaryLine line = new SummaryLine();
            line.productCode = priced.productCode;
            line.productName = nameByCode.get(priced.productCode);
            line.quantity = priced.quantity;
            line.unitPrice = priced.unitPrice;
            line.lineAmount = priced.lineAmount;
            outcome.lines.add(line);
        }

        String total = ErpMessages.money(result.totalAmount, result.currencyCode);
        if (!confirmed) {
            outcome.status = SIMULATED;
            outcome.message =
                'Order ' +
                draft.purchaseOrder +
                ' would total ' +
                total +
                ', leaving ' +
                ErpMessages.money(result.availableAfterOrder, result.currencyCode) +
                ' of credit. Nothing is ordered yet: shall I place it?';
        } else if (result.replayed) {
            outcome.status = ALREADY_CREATED;
            outcome.message =
                'Purchase order ' +
                draft.purchaseOrder +
                ' was already placed as ' +
                result.orderNumber +
                ' (' +
                total +
                '); I did not order it a second time.';
        } else {
            outcome.status = CREATED;
            outcome.message =
                'Order ' +
                result.orderNumber +
                ' is placed in the ERP for purchase order ' +
                draft.purchaseOrder +
                ', total ' +
                total +
                '.';
        }
        return outcome;
    }

    @TestVisible
    private static OrderOutcome refusalFor(ErpClient.OrderResult result, String purchaseOrder, Boolean confirmed) {
        String code = result.errorCode;
        if (code == 'CREDIT_LIMIT_EXCEEDED') {
            return failure(code, 'This order is over your credit. ' + result.erpMessage);
        }
        if (code == 'PARTNER_BLOCKED') {
            return failure(code, ErpMessages.blocked());
        }
        if (code == 'IDEMPOTENCY_KEY_REUSED') {
            return failure(
                'PURCHASE_ORDER_ALREADY_USED',
                'Purchase order ' +
                    purchaseOrder +
                    ' was already used for a different order; please give a new purchase order number.'
            );
        }
        if (code == 'UNKNOWN_PRODUCT') {
            return failure(
                code,
                'The ERP does not sell one of these products; please check the products with your account manager.'
            );
        }
        if (confirmed && code == ErpClient.ERP_UNAVAILABLE) {
            // A timeout may come after the ERP created the order. The purchase order number makes asking again safe.
            return failure(
                code,
                'I could not confirm the order with the ERP. Ask me again with the same purchase order number: I will check, and it will not be ordered twice.'
            );
        }
        if (code == ErpClient.PARTNER_NOT_IN_ERP || code == ErpClient.ERP_BUSY || code == ErpClient.ERP_ACCESS_DENIED) {
            return failure(code, ErpMessages.forFailure(code));
        }
        // INVALID_REQUEST and anything else the ERP refused that this client should have prevented.
        System.debug(LoggingLevel.ERROR, 'ERP refused an order with ' + code + ': ' + result.erpMessage);
        return failure(ErpClient.ERP_UNAVAILABLE, ErpMessages.forFailure(ErpClient.ERP_UNAVAILABLE));
    }

    private static OrderOutcome failure(String errorCode, String message) {
        OrderOutcome outcome = new OrderOutcome();
        outcome.errorCode = errorCode;
        outcome.message = message;
        return outcome;
    }
}
