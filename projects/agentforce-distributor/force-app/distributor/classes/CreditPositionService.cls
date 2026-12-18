/**
 * A partner's credit position, read live from the ERP (D-66): credit limit, open balance, what is left to order with,
 * and whether the ERP blocks new orders.
 *
 * The partner code comes from the partner's own account, read in user mode; the ERP is asked only about it. An
 * account the user cannot see gets the same answer as one without a partner code.
 *
 * Bulk-safe for queries: one query whatever the number of requests. The ERP has no bulk route, so there is one
 * callout per distinct partner; an agent turn asks for one.
 */
public with sharing class CreditPositionService {
    public class CreditResult {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public String currencyCode;
        public Decimal creditLimit;
        public Decimal openBalance;
        public Decimal availableCredit;
        public Boolean blocked;
    }

    public static List<CreditResult> getCreditPositions(List<Id> accountIds) {
        Map<Id, Account> accounts = AccountSelector.selectPartnerCodesByIds(new Set<Id>(withoutNulls(accountIds)));
        Set<String> partnerCodes = new Set<String>();
        for (Account record : accounts.values()) {
            if (String.isNotBlank(record.Partner_Code__c)) {
                partnerCodes.add(record.Partner_Code__c);
            }
        }
        Map<String, ErpClient.CreditPosition> positions = ErpClient.getCreditPositions(partnerCodes);

        List<CreditResult> results = new List<CreditResult>();
        for (Id accountId : accountIds) {
            Account record = accountId == null ? null : accounts.get(accountId);
            String partnerCode = record == null ? null : record.Partner_Code__c;
            if (accountId == null) {
                results.add(failure('MISSING_ACCOUNT', 'I could not tell which partner account you are asking for.'));
            } else if (String.isBlank(partnerCode)) {
                results.add(failure('PARTNER_NOT_FOUND', 'I found no credit information for your account.'));
            } else {
                results.add(toResult(positions.get(partnerCode)));
            }
        }
        return results;
    }

    private static CreditResult toResult(ErpClient.CreditPosition position) {
        if (!position.success) {
            return failure(position.errorCode, messageFor(position.errorCode));
        }
        CreditResult result = new CreditResult();
        result.success = true;
        result.currencyCode = position.currencyCode;
        result.creditLimit = position.creditLimit;
        result.openBalance = position.openBalance;
        result.availableCredit = position.availableCredit;
        result.blocked = position.blocked;
        result.message = position.blocked
            ? 'Your account is blocked for new orders in the ERP; please contact your account manager.'
            : 'You can order up to ' + money(position.availableCredit, position.currencyCode) + ' more on credit.';
        return result;
    }

    @TestVisible
    private static String messageFor(String errorCode) {
        if (errorCode == ErpClient.PARTNER_NOT_IN_ERP) {
            return 'Your account is not set up in the ERP yet; please contact your account manager.';
        }
        if (errorCode == ErpClient.ERP_BUSY) {
            return 'The ERP is busy right now; please try again in a minute.';
        }
        return 'I cannot reach the ERP right now; please try again later.';
    }

    private static CreditResult failure(String errorCode, String message) {
        CreditResult result = new CreditResult();
        result.errorCode = errorCode;
        result.message = message;
        return result;
    }

    @TestVisible
    private static String money(Decimal amount, String currencyCode) {
        return amount.setScale(2).toPlainString() + ' ' + currencyCode;
    }

    private static List<Id> withoutNulls(List<Id> ids) {
        List<Id> kept = new List<Id>();
        for (Id value : ids) {
            if (value != null) {
                kept.add(value);
            }
        }
        return kept;
    }
}
