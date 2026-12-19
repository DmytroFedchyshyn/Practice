/**
 * Ties messenger users to partner contacts (D-73, D-74, D-75, D-78), the same way for every messenger.
 *
 * A manager issues a one-time code for a partner's contact; only its hash is stored, as a Pending link with no
 * channel. The contact sends the code from any messenger, and the gateway redeems it with the channel and the hash of
 * the user: the link becomes Active for that channel and the user acts as that contact, for the contact's account,
 * from then on. The account is never stored on the link: it is read from the contact each time, so a contact moved to
 * another account takes the chat along and a contact without an account links nothing. One contact may link several
 * messengers. The gateway asks which contact and account a user acts for before each agent session.
 *
 * Reads run in user mode: the manager needs create access on the link and read on the contact; the bridge's user
 * sees every link through View All on its own permission set and the account through a formula field, with no access
 * to contacts. Links are private to the manager who issued them, so the bridge changes a link it found by code or
 * chat hash in system mode (see changeLinks).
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
        public Id contactId;
        public Id accountId;
        /** The contact's first name, for the gateway's own messages (D-85); null when the contact has none. */
        public String firstName;
    }

    /**
     * One code per contact of a partner account the user can see. A contact the user cannot see gets
     * CONTACT_NOT_FOUND; a contact whose account is not a partner (no partner code) gets NOT_A_PARTNER_CONTACT.
     */
    public static List<IssuedCode> issueCodes(List<Id> contactIds) {
        Set<Id> ids = new Set<Id>();
        for (Id contactId : contactIds) {
            if (contactId != null) {
                ids.add(contactId);
            }
        }
        Map<Id, Contact> visible = ContactSelector.selectWithPartnerCodeByIds(ids);
        Datetime expiresAt = MessengerLinkRules.expiresAt(Datetime.now());

        List<IssuedCode> issued = new List<IssuedCode>();
        List<Messenger_Link__c> links = new List<Messenger_Link__c>();
        for (Id contactId : contactIds) {
            IssuedCode result = new IssuedCode();
            issued.add(result);
            Contact person = contactId == null ? null : visible.get(contactId);
            if (person == null) {
                result.errorCode = 'CONTACT_NOT_FOUND';
                result.message = 'No contact to issue a code for.';
                continue;
            }
            if (person.AccountId == null || String.isBlank(person.Account.Partner_Code__c)) {
                result.errorCode = 'NOT_A_PARTNER_CONTACT';
                result.message = 'The contact belongs to no partner account, so a chat would act for no one.';
                continue;
            }
            result.code = MessengerLinkRules.newCode();
            result.expiresAt = expiresAt;
            links.add(
                new Messenger_Link__c(
                    Contact__c = contactId,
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
                    ': the contact sends it to the distributor\'s bot in Telegram, WhatsApp or Slack within ' +
                    MessengerLinkRules.CODE_MINUTES +
                    ' minutes. It works once.';
            }
        }
        return issued;
    }

    /**
     * Activates the Pending link whose code was sent from the chat. A chat that was linked before is moved to the new
     * contact: its old link is revoked. An unknown, used and expired code get the same answer, and so does the code of
     * a contact that has lost its account since.
     */
    public static LinkResult redeem(String channel, String userHash, String typedCode) {
        if (!isKnownChannel(channel) || !MessengerLinkRules.isUserHash(userHash)) {
            return failure('INVALID_REQUEST');
        }
        String code = MessengerLinkRules.normalizeCode(typedCode);
        List<Messenger_Link__c> pending = code == null
            ? new List<Messenger_Link__c>()
            : MessengerLinkSelector.selectPendingByCodeHash(MessengerLinkRules.hash(code));
        if (
            pending.isEmpty() ||
            pending[0].Code_Expires_At__c < Datetime.now() ||
            String.isBlank(pending[0].Partner_Account_Id__c)
        ) {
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

        return linked(pending[0]);
    }

    /**
     * @return the contact the chat acts as and the contact's account, as a result with NOT_LINKED when the chat has no
     *         active link or its contact has no account
     */
    public static LinkResult findLink(String channel, String userHash) {
        if (!isKnownChannel(channel) || !MessengerLinkRules.isUserHash(userHash)) {
            return failure('INVALID_REQUEST');
        }
        List<Messenger_Link__c> active = MessengerLinkSelector.selectActiveByUserHash(channel, userHash);
        if (active.isEmpty() || String.isBlank(active[0].Partner_Account_Id__c)) {
            return failure('NOT_LINKED');
        }
        return linked(active[0]);
    }

    /** Revokes the chat's link, also one whose contact has lost its account; a chat without one gets NOT_LINKED. */
    public static LinkResult unlink(String channel, String userHash) {
        if (!isKnownChannel(channel) || !MessengerLinkRules.isUserHash(userHash)) {
            return failure('INVALID_REQUEST');
        }
        List<Messenger_Link__c> active = MessengerLinkSelector.selectActiveByUserHash(channel, userHash);
        if (active.isEmpty()) {
            return failure('NOT_LINKED');
        }
        changeLinks(
            new List<Messenger_Link__c>{
                new Messenger_Link__c(Id = active[0].Id, Status__c = 'Revoked', External_User_Hash__c = null)
            }
        );
        return linked(active[0]);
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

    private static LinkResult linked(Messenger_Link__c link) {
        LinkResult result = new LinkResult();
        result.success = true;
        result.contactId = link.Contact__c;
        result.firstName = String.isBlank(link.Contact_First_Name__c) ? null : link.Contact_First_Name__c;
        result.accountId = String.isBlank(link.Partner_Account_Id__c) ? null : (Id) link.Partner_Account_Id__c;
        return result;
    }

    private static LinkResult failure(String errorCode) {
        LinkResult result = new LinkResult();
        result.errorCode = errorCode;
        return result;
    }
}
