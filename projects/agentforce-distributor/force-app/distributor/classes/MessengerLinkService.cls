/**
 * Ties messenger users to partner accounts (D-73, D-74, D-75), the same way for every messenger.
 *
 * A manager issues a one-time code for an account; only its hash is stored, as a Pending link with no channel. The
 * partner sends the code from any messenger, and the gateway redeems it with the channel and the hash of the user: the
 * link becomes Active for that channel and the user acts for that account from then on. One partner may link several
 * messengers. The gateway asks which account a user acts for before each agent session.
 *
 * Reads run in user mode: the manager needs create access on the link and read on the account; the bridge's user
 * sees every link through View All on its own permission set. Links are private to the manager who issued them, so
 * the bridge changes a link it found by code or chat hash in system mode (see changeLinks).
 */
public with sharing class MessengerLinkService {
    private static DstDml dml = DstDmlProvider.get();

    public class IssuedCode {
        public Boolean success = false;
        public String errorCode;
        public String message;
        /** The code in clear, returned this once. */
        public String code;
        public Datetime expiresAt;
    }

    public class LinkResult {
        public Boolean success = false;
        public String errorCode;
        public Id accountId;
    }

    /** One code per account the user can see; an account the user cannot see gets ACCOUNT_NOT_FOUND. */
    public static List<IssuedCode> issueCodes(List<Id> accountIds) {
        Set<Id> ids = new Set<Id>();
        for (Id accountId : accountIds) {
            if (accountId != null) {
                ids.add(accountId);
            }
        }
        Map<Id, Account> visible = AccountSelector.selectPartnerCodesByIds(ids);
        Datetime expiresAt = MessengerLinkRules.expiresAt(Datetime.now());

        List<IssuedCode> issued = new List<IssuedCode>();
        List<Messenger_Link__c> links = new List<Messenger_Link__c>();
        for (Id accountId : accountIds) {
            IssuedCode result = new IssuedCode();
            issued.add(result);
            if (accountId == null || !visible.containsKey(accountId)) {
                result.errorCode = 'ACCOUNT_NOT_FOUND';
                result.message = 'No account to issue a code for.';
                continue;
            }
            result.code = MessengerLinkRules.newCode();
            result.expiresAt = expiresAt;
            links.add(
                new Messenger_Link__c(
                    Account__c = accountId,
                    Status__c = 'Pending',
                    Code_Hash__c = MessengerLinkRules.hash(result.code),
                    Code_Expires_At__c = expiresAt
                )
            );
        }
        dml.insertAll(links, DstDmlMode.USER);

        for (IssuedCode result : issued) {
            if (result.code != null) {
                result.success = true;
                result.message =
                    'Code ' +
                    result.code +
                    ': the partner sends it to the distributor\'s bot in Telegram within ' +
                    MessengerLinkRules.CODE_MINUTES +
                    ' minutes. It works once.';
            }
        }
        return issued;
    }

    /**
     * Activates the Pending link whose code was sent from the chat. A chat that was linked before is moved to the new
     * account: its old link is revoked. An unknown, used and expired code get the same answer.
     */
    public static LinkResult redeem(String channel, String userHash, String typedCode) {
        if (!isKnownChannel(channel) || !MessengerLinkRules.isUserHash(userHash)) {
            return failure('INVALID_REQUEST');
        }
        String code = MessengerLinkRules.normalizeCode(typedCode);
        List<Messenger_Link__c> pending = code == null
            ? new List<Messenger_Link__c>()
            : MessengerLinkSelector.selectPendingByCodeHash(MessengerLinkRules.hash(code));
        if (pending.isEmpty() || pending[0].Code_Expires_At__c < Datetime.now()) {
            return failure('INVALID_OR_EXPIRED_CODE');
        }

        // The unique chat hash moves to the new link, so the old one is cleared first, in its own statement.
        List<Messenger_Link__c> previous = MessengerLinkSelector.selectActiveByUserHash(channel, userHash);
        if (!previous.isEmpty()) {
            changeLinks(
                new List<Messenger_Link__c>{
                    new Messenger_Link__c(Id = previous[0].Id, Status__c = 'Revoked', External_User_Hash__c = null)
                }
            );
        }
        changeLinks(
            new List<Messenger_Link__c>{
                new Messenger_Link__c(
                    Id = pending[0].Id,
                    Channel__c = channel,
                    Status__c = 'Active',
                    External_User_Hash__c = userHash,
                    Code_Hash__c = null,
                    Linked_At__c = Datetime.now()
                )
            }
        );

        LinkResult result = new LinkResult();
        result.success = true;
        result.accountId = pending[0].Account__c;
        return result;
    }

    /** @return the account the chat acts for, as a result with NOT_LINKED when there is none */
    public static LinkResult findAccount(String channel, String userHash) {
        if (!isKnownChannel(channel) || !MessengerLinkRules.isUserHash(userHash)) {
            return failure('INVALID_REQUEST');
        }
        List<Messenger_Link__c> active = MessengerLinkSelector.selectActiveByUserHash(channel, userHash);
        if (active.isEmpty()) {
            return failure('NOT_LINKED');
        }
        LinkResult result = new LinkResult();
        result.success = true;
        result.accountId = active[0].Account__c;
        return result;
    }

    /** Revokes the chat's link; a chat without one gets NOT_LINKED. */
    public static LinkResult unlink(String channel, String userHash) {
        LinkResult found = findAccount(channel, userHash);
        if (!found.success) {
            return found;
        }
        List<Messenger_Link__c> active = MessengerLinkSelector.selectActiveByUserHash(channel, userHash);
        changeLinks(
            new List<Messenger_Link__c>{
                new Messenger_Link__c(Id = active[0].Id, Status__c = 'Revoked', External_User_Hash__c = null)
            }
        );
        return found;
    }

    /**
     * System mode without sharing (SEC-04): a link is owned by the manager who issued it and private, and the bridge's
     * user may not own or delete links (Modify All would bring Delete). It changes only the status, the chat hash, the
     * code hash and the link time of a link it has just found in user mode by the code's hash or the chat's hash.
     */
    private static void changeLinks(List<Messenger_Link__c> links) {
        dml.updateAll(links, DstDmlMode.SYSTEM_WITHOUT_SHARING);
    }

    /** A channel is a value of Messenger_Link__c.Channel__c: a new messenger is one picklist value, no code change. */
    public static Boolean isKnownChannel(String channel) {
        if (String.isBlank(channel)) {
            return false;
        }
        for (Schema.PicklistEntry entry : Messenger_Link__c.Channel__c.getDescribe().getPicklistValues()) {
            if (entry.isActive() && entry.getValue() == channel) {
                return true;
            }
        }
        return false;
    }

    private static LinkResult failure(String errorCode) {
        LinkResult result = new LinkResult();
        result.errorCode = errorCode;
        return result;
    }
}
