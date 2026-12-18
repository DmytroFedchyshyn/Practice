/**
 * Sums up a partner's business with the distributor from the partner insights in Data Cloud (D-78): activated
 * orders, their amount, the days since the last one, and the partner's return requests with their return rate.
 *
 * Each request reads only its own account (AGT-06). Bulk-safe: one Data Cloud query per call, whatever the number of
 * requests.
 */
public with sharing class PartnerSummaryService {
    public class SummaryResult {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public Boolean hasOrders = false;
        public Integer orderCount;
        public Decimal orderAmount;
        public Decimal averageOrderAmount;
        public Integer daysSinceLastOrder;
        public Integer returnCount = 0;
        public Integer returnedQuantity = 0;
        public Integer approvedCount = 0;
        public Integer rejectedCount = 0;
        public Integer openCount = 0;
        /** Return requests per 100 activated orders, rounded to a whole number. */
        public Integer returnRatePercent;
    }

    /**
     * @param accountIds the partner account of each request, from the session; null when the session has none
     * @return one result per account, in the same order
     */
    public static List<SummaryResult> getSummaries(List<Id> accountIds) {
        Set<Id> wanted = new Set<Id>(accountIds);
        wanted.remove(null);
        Map<Id, PartnerInsightSelector.PartnerSummaryRow> rows;
        Boolean readable = true;
        try {
            rows = PartnerInsightSelector.selectByAccountIds(wanted);
        } catch (Exception e) {
            // Answered as PARTNER_INSIGHT_UNAVAILABLE below; the cause stays in the debug log.
            System.debug(LoggingLevel.ERROR, 'Partner insight query failed: ' + e.getMessage());
            readable = false;
            rows = new Map<Id, PartnerInsightSelector.PartnerSummaryRow>();
        }

        List<SummaryResult> results = new List<SummaryResult>();
        for (Id accountId : accountIds) {
            SummaryResult result = new SummaryResult();
            results.add(result);
            if (accountId == null) {
                result.errorCode = 'MISSING_ACCOUNT';
                result.message = 'The partner account is not known in this session.';
            } else if (!readable) {
                result.errorCode = 'PARTNER_INSIGHT_UNAVAILABLE';
                result.message = 'The order and return overview cannot be read right now.';
            } else if (!rows.containsKey(accountId)) {
                result.success = true;
                result.message = 'The partner has no activated orders yet.';
            } else {
                fill(result, rows.get(accountId));
                result.success = true;
                result.message =
                    result.orderCount +
                    ' activated order(s) and ' +
                    result.returnCount +
                    ' return request(s).';
            }
        }
        return results;
    }

    private static void fill(SummaryResult result, PartnerInsightSelector.PartnerSummaryRow row) {
        result.hasOrders = true;
        result.orderCount = toInteger(row.orderCount);
        result.orderAmount = row.orderAmount == null ? null : row.orderAmount.setScale(2);
        result.averageOrderAmount = row.averageOrderAmount == null ? null : row.averageOrderAmount.setScale(2);
        result.daysSinceLastOrder = toInteger(row.daysSinceLastOrder);
        result.returnCount = toCount(row.returnCount);
        result.returnedQuantity = toCount(row.returnedQuantity);
        result.approvedCount = toCount(row.approvedCount);
        result.rejectedCount = toCount(row.rejectedCount);
        result.openCount = toCount(row.openCount);
        result.returnRatePercent = returnRatePercent(result.returnCount, result.orderCount);
    }

    @TestVisible
    private static Integer returnRatePercent(Integer returns, Integer orders) {
        if (orders == null || orders == 0) {
            return null;
        }
        return (Decimal.valueOf(returns) * 100 / orders).setScale(0, RoundingMode.HALF_UP).intValue();
    }

    private static Integer toInteger(Decimal value) {
        return value == null ? null : value.intValue();
    }

    private static Integer toCount(Decimal value) {
        return value == null ? 0 : value.intValue();
    }
}
