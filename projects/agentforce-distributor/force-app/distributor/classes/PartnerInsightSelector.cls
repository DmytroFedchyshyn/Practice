/**
 * All reads of the partner insights in Data Cloud (D-78): Partner_Order_Summary__cio over the activated orders and
 * Partner_Return_Summary__cio over the return requests, one row per partner account in each.
 *
 * Like ErpStockInsightSelector, it runs as the current user through the default data space; Data Cloud SQL has no
 * WITH USER_MODE, so every read is filtered by the accounts it is given. The insights are as fresh as their last run.
 */
public inherited sharing class PartnerInsightSelector {
    @TestVisible
    private static final String DATA_SPACE = 'default';

    public class PartnerSummaryRow {
        public Id accountId;
        public Decimal orderCount;
        public Decimal orderAmount;
        public Decimal averageOrderAmount;
        public Decimal daysSinceLastOrder;
        public Decimal returnCount;
        public Decimal returnedQuantity;
        public Decimal approvedCount;
        public Decimal rejectedCount;
        public Decimal openCount;
    }

    /**
     * Both insights joined per account, for the given accounts only. An account without activated orders has no row;
     * an account without returns has null return counts.
     */
    public static Map<Id, PartnerSummaryRow> selectByAccountIds(Set<Id> accountIds) {
        Map<Id, PartnerSummaryRow> byAccount = new Map<Id, PartnerSummaryRow>();
        if (accountIds.isEmpty()) {
            return byAccount;
        }
        List<String> placeholders = new List<String>();
        ConnectApi.QuerySqlInput input = new ConnectApi.QuerySqlInput();
        input.sqlParameters = new List<ConnectApi.QuerySqlParameterItem>();
        Integer i = 0;
        for (Id accountId : accountIds) {
            ConnectApi.QuerySqlParameterItem parameter = new ConnectApi.QuerySqlParameterItem();
            parameter.name = 'account' + i;
            parameter.type = ConnectApi.TypeEnum.VARCHAR;
            parameter.value = String.valueOf(accountId);
            input.sqlParameters.add(parameter);
            placeholders.add(':account' + i);
            i++;
        }
        input.sql =
            'SELECT o.account_id__c, o.order_count__c, o.order_amount__c, o.average_order_amount__c, ' +
            'o.days_since_last_order__c, r.return_count__c, r.returned_quantity__c, r.approved_count__c, ' +
            'r.rejected_count__c, r.open_count__c ' +
            'FROM Partner_Order_Summary__cio o ' +
            'LEFT JOIN Partner_Return_Summary__cio r ON r.account_id__c = o.account_id__c ' +
            'WHERE o.account_id__c IN (' +
            String.join(placeholders, ', ') +
            ')';

        for (sfsqlquery.Row row : sfsqlquery.SqlStatement.create(input, DATA_SPACE).execute()) {
            PartnerSummaryRow summary = new PartnerSummaryRow();
            summary.accountId = Id.valueOf(row.getString('account_id__c'));
            summary.orderCount = row.getDecimal('order_count__c');
            summary.orderAmount = row.getDecimal('order_amount__c');
            summary.averageOrderAmount = row.getDecimal('average_order_amount__c');
            summary.daysSinceLastOrder = row.getDecimal('days_since_last_order__c');
            summary.returnCount = row.getDecimal('return_count__c');
            summary.returnedQuantity = row.getDecimal('returned_quantity__c');
            summary.approvedCount = row.getDecimal('approved_count__c');
            summary.rejectedCount = row.getDecimal('rejected_count__c');
            summary.openCount = row.getDecimal('open_count__c');
            byAccount.put(summary.accountId, summary);
        }
        return byAccount;
    }
}
