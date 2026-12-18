@IsTest
private class ErpOrderRulesTest {
    @IsTest
    static void readsQuantityAndProductPerLine() {
        ErpOrderRules.ParsedLines parsed = ErpOrderRules.parseLines(' 2 x DST-1001; 10X wood screws\n3 × hammer ;');

        Assert.isNull(parsed.errorCode, 'Message: ' + parsed.message);
        Assert.areEqual(3, parsed.lines.size());
        Assert.areEqual(2, parsed.lines[0].quantity);
        Assert.areEqual('DST-1001', parsed.lines[0].product);
        Assert.areEqual(10, parsed.lines[1].quantity);
        Assert.areEqual('wood screws', parsed.lines[1].product);
        Assert.areEqual('hammer', parsed.lines[2].product);
    }

    @IsTest
    static void keepsAnXInsideTheProductName() {
        ErpOrderRules.ParsedLines parsed = ErpOrderRules.parseLines('5 x Wood Screws 4x40');

        Assert.areEqual(5, parsed.lines[0].quantity);
        Assert.areEqual('Wood Screws 4x40', parsed.lines[0].product);
    }

    @IsTest
    static void refusesTextItCannotRead() {
        Assert.areEqual('LINES_REQUIRED', ErpOrderRules.parseLines('  ').errorCode);
        Assert.areEqual('LINES_REQUIRED', ErpOrderRules.parseLines(' ; ').errorCode);
        Assert.areEqual('INVALID_LINES', ErpOrderRules.parseLines('two drills').errorCode);
        Assert.areEqual('INVALID_LINES', ErpOrderRules.parseLines('2 x DST-1001; drill').errorCode);
        Assert.areEqual('INVALID_QUANTITY', ErpOrderRules.parseLines('0 x drill').errorCode);
        Assert.areEqual('INVALID_QUANTITY', ErpOrderRules.parseLines('10001 x drill').errorCode);
        Assert.isTrue(ErpOrderRules.parseLines('two drills').lines.isEmpty(), 'A refused text gives no lines');
    }

    @IsTest
    static void refusesMoreLinesThanAnOrderHolds() {
        List<String> lines = new List<String>();
        for (Integer i = 0; i <= ErpOrderRules.MAX_LINES; i++) {
            lines.add('1 x item' + i);
        }
        Assert.areEqual('TOO_MANY_LINES', ErpOrderRules.parseLines(String.join(lines, ';')).errorCode);
    }

    @IsTest
    static void acceptsOnlyUsablePurchaseOrderNumbers() {
        Assert.areEqual('PO-2026/118', ErpOrderRules.normalizePurchaseOrder('  PO-2026/118 '));
        Assert.areEqual('order 7', ErpOrderRules.normalizePurchaseOrder('order 7'));
        Assert.isNull(ErpOrderRules.normalizePurchaseOrder(null));
        Assert.isNull(ErpOrderRules.normalizePurchaseOrder('   '));
        Assert.isNull(ErpOrderRules.normalizePurchaseOrder('-PO'), 'Starts with a letter or digit');
        Assert.isNull(ErpOrderRules.normalizePurchaseOrder('PO#7'));
        Assert.isNull(ErpOrderRules.normalizePurchaseOrder('P'.repeat(41)));
    }

    @IsTest
    static void givesTheSameKeyToTheSamePurchaseOrderOfAPartner() {
        String key = ErpOrderRules.idempotencyKey('BOR-001', 'PO-7');

        Assert.areEqual(key, ErpOrderRules.idempotencyKey('BOR-001', 'po-7'), 'Case does not matter');
        Assert.areNotEqual(key, ErpOrderRules.idempotencyKey('BOR-001', 'PO-8'));
        Assert.areNotEqual(key, ErpOrderRules.idempotencyKey('KES-002', 'PO-7'), 'Two partners may use one number');
        Assert.isTrue(Pattern.matches('po-[0-9a-f]{40}', key), key);
    }

    @IsTest
    static void acceptsADeliveryDayFromTomorrowToNinetyDaysAhead() {
        Date today = Date.newInstance(2026, 12, 19);

        Assert.areEqual(Date.newInstance(2026, 12, 23), ErpOrderRules.deliveryDate('2026-12-23', today));
        Assert.areEqual(Date.newInstance(2026, 12, 20), ErpOrderRules.deliveryDate(' 2026-12-20 ', today));
        Assert.areEqual(Date.newInstance(2027, 3, 19), ErpOrderRules.deliveryDate('2027-03-19', today), '90 days');
        Assert.isNull(ErpOrderRules.deliveryDate('2027-03-20', today), '91 days');
        Assert.isNull(ErpOrderRules.deliveryDate('2026-12-19', today), 'Today');
        Assert.isNull(ErpOrderRules.deliveryDate('2026-02-30', today), 'No such day');
        Assert.isNull(ErpOrderRules.deliveryDate('next week', today));
        Assert.isNull(ErpOrderRules.deliveryDate('23.12.2026', today));
        Assert.isNull(ErpOrderRules.deliveryDate(null, today));
    }
}
