/**
 * What the partner hears when the ERP could not answer, and how amounts are written. Shared by the ERP services so
 * that every action says the same thing for the same failure.
 */
public with sharing class ErpMessages {
    public static String forFailure(String errorCode) {
        if (errorCode == ErpClient.PARTNER_NOT_IN_ERP) {
            return 'Your account is not set up in the ERP yet; please contact your account manager.';
        }
        if (errorCode == ErpClient.ERP_BUSY) {
            return 'The ERP is busy right now; please try again in a minute.';
        }
        // ERP_ACCESS_DENIED is a setup problem, not the partner's to fix: they hear the same as for an outage.
        return 'I cannot reach the ERP right now; please try again later.';
    }

    public static String blocked() {
        return 'Your account is blocked for new orders in the ERP; please contact your account manager.';
    }

    public static String money(Decimal amount, String currencyCode) {
        return amount.setScale(2).toPlainString() + ' ' + currencyCode;
    }
}
