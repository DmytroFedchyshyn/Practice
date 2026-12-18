@IsTest
private class MessengerLinkRulesTest {
    @IsTest
    static void issuesCodesFromTheAlphabetOnly() {
        Set<String> seen = new Set<String>();
        for (Integer i = 0; i < 50; i++) {
            String code = MessengerLinkRules.newCode();
            Assert.areEqual(MessengerLinkRules.CODE_LENGTH, code.length());
            Assert.areEqual(code, MessengerLinkRules.normalizeCode(code), 'A new code is already normal: ' + code);
            seen.add(code);
        }
        Assert.isTrue(seen.size() > 45, 'Codes repeat too often: ' + seen.size());
    }

    @IsTest
    static void readsACodeAsThePartnerTypesIt() {
        Assert.areEqual('7KQ2MXRT', MessengerLinkRules.normalizeCode(' 7kq2-mxrt '));
        Assert.areEqual('7KQ2MXRT', MessengerLinkRules.normalizeCode('7KQ2 MXRT'));
        Assert.isNull(MessengerLinkRules.normalizeCode('7KQ2MXR'), 'Too short');
        Assert.isNull(MessengerLinkRules.normalizeCode('7KQ2MXR0'), 'Zero is not in the alphabet');
        Assert.isNull(MessengerLinkRules.normalizeCode(null));
    }

    @IsTest
    static void acceptsOnlyAHexSha256AsAChat() {
        String hash = MessengerLinkRules.hash('123456789');
        Assert.isTrue(MessengerLinkRules.isUserHash(hash), hash);
        Assert.isFalse(MessengerLinkRules.isUserHash('123456789'), 'A raw chat id is refused');
        Assert.isFalse(MessengerLinkRules.isUserHash(hash.toUpperCase()));
        Assert.isFalse(MessengerLinkRules.isUserHash(null));
    }

    @IsTest
    static void keepsACodeForHalfAnHour() {
        Datetime issued = Datetime.newInstanceGmt(2026, 12, 18, 10, 0, 0);
        Assert.areEqual(Datetime.newInstanceGmt(2026, 12, 18, 10, 30, 0), MessengerLinkRules.expiresAt(issued));
    }
}
