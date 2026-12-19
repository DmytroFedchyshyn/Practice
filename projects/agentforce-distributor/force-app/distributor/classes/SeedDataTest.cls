@IsTest
private class SeedDataTest {
    @IsTest
    static void runCreatesTheWholeDataSet() {
        Test.startTest();
        Map<String, Integer> counts = SeedData.run();
        Test.stopTest();

        Assert.areEqual(3, counts.get('Account'), 'One account per partner');
        Assert.areEqual(3, [SELECT COUNT() FROM Account WHERE Partner_Code__c != NULL]);
        Assert.areEqual(6, [SELECT COUNT() FROM Contact WHERE Account.Partner_Code__c != NULL]);
        Assert.areEqual(8, [SELECT COUNT() FROM Product2 WHERE ProductCode LIKE :(SeedData.PRODUCT_CODE_PREFIX + '%')]);
        Assert.areEqual(16, [SELECT COUNT() FROM Stock_Level__c], 'Every product in both warehouses');
        Assert.areEqual(33, [SELECT COUNT() FROM Order], 'Six orders per partner plus 15 history orders');
        Assert.areEqual(66, [SELECT COUNT() FROM OrderItem], 'Two lines per order');
        Assert.areEqual(6, [SELECT COUNT() FROM Return_Request__c]);
    }

    @IsTest
    static void partnersDifferInVolumeValueAndReturns() {
        SeedData.run();

        Map<String, Integer> ordersByPartner = new Map<String, Integer>();
        Map<String, Decimal> amountByPartner = new Map<String, Decimal>();
        for (AggregateResult row : [
            SELECT Account.Partner_Code__c code, COUNT(Id) total, SUM(TotalAmount) amount
            FROM Order
            WHERE Status = 'Activated'
            GROUP BY Account.Partner_Code__c
        ]) {
            ordersByPartner.put((String) row.get('code'), (Integer) row.get('total'));
            amountByPartner.put((String) row.get('code'), (Decimal) row.get('amount'));
        }
        Assert.areEqual(13, ordersByPartner.get('BOR-001'), 'Borealis buys every month');
        Assert.areEqual(7, ordersByPartner.get('KES-002'), 'Kestrel buys rarely');
        Assert.areEqual(10, ordersByPartner.get('MAR-003'));
        Assert.isTrue(
            amountByPartner.get('MAR-003') > amountByPartner.get('BOR-001'),
            'Marlow and Finch buys the most by value'
        );

        Map<String, Integer> returnsByPartner = new Map<String, Integer>();
        for (AggregateResult row : [
            SELECT Account__r.Partner_Code__c code, COUNT(Id) total
            FROM Return_Request__c
            GROUP BY Account__r.Partner_Code__c
        ]) {
            returnsByPartner.put((String) row.get('code'), (Integer) row.get('total'));
        }
        Assert.areEqual(2, returnsByPartner.get('BOR-001'));
        Assert.areEqual(3, returnsByPartner.get('KES-002'), 'Kestrel returns the most');
        Assert.areEqual(1, returnsByPartner.get('MAR-003'));
    }

    @IsTest
    static void ordersCoverEveryFulfillmentStatus() {
        SeedData.run();

        Map<String, Integer> byStatus = new Map<String, Integer>();
        for (AggregateResult row : [
            SELECT Fulfillment_Status__c status, COUNT(Id) total
            FROM Order
            GROUP BY Fulfillment_Status__c
        ]) {
            byStatus.put((String) row.get('status'), (Integer) row.get('total'));
        }
        Assert.areEqual(3, byStatus.get('Processing'));
        Assert.areEqual(3, byStatus.get('Picking'));
        Assert.areEqual(3, byStatus.get('Shipped'));
        Assert.areEqual(21, byStatus.get('Delivered'), 'Two delivered shapes per partner plus the history');
        Assert.areEqual(3, byStatus.get('Cancelled'));

        Assert.areEqual(
            30,
            [SELECT COUNT() FROM Order WHERE Status = 'Activated'],
            'Everything but cancelled orders is activated'
        );
        Assert.areEqual(
            0,
            [
                SELECT COUNT()
                FROM Order
                WHERE Fulfillment_Status__c = 'Delivered' AND (Delivered_Date__c = NULL OR Tracking_Number__c = NULL)
            ],
            'Delivered orders carry a delivery date and a tracking number'
        );
    }

    @IsTest
    static void stockMixIncludesOutOfStockAndFullyReserved() {
        SeedData.run();

        Assert.isTrue(
            [SELECT COUNT() FROM Stock_Level__c WHERE Quantity_On_Hand__c = 0] > 0,
            'Some products are out of stock'
        );
        Assert.isTrue(
            [SELECT COUNT() FROM Stock_Level__c WHERE Quantity_On_Hand__c > 0 AND Quantity_Available__c = 0] > 0,
            'Some stock is fully reserved'
        );
        Assert.areEqual(
            0,
            [SELECT COUNT() FROM Stock_Level__c WHERE Quantity_Available__c < 0],
            'Never more reserved than on hand'
        );
    }

    @IsTest
    static void returnRequestsBelongToTheOrderAccount() {
        SeedData.run();

        for (Return_Request__c request : [
            SELECT Account__c, Order__r.AccountId, Product__c, Requested_By__r.AccountId
            FROM Return_Request__c
        ]) {
            Assert.areEqual(request.Order__r.AccountId, request.Account__c, 'Request and order share the partner');
            Assert.areEqual(request.Account__c, request.Requested_By__r.AccountId, 'Requester works for the partner');
            Assert.isNotNull(request.Product__c);
        }
    }

    @IsTest
    static void contactsCarryAPhoneForIdentityResolution() {
        SeedData.run();

        Assert.areEqual(
            0,
            [SELECT COUNT() FROM Contact WHERE Account.Partner_Code__c != NULL AND Phone = NULL],
            'Every partner contact has a phone'
        );
        Assert.areEqual(
            0,
            [SELECT COUNT() FROM Contact WHERE Account.Partner_Code__c != NULL AND (NOT Phone LIKE '+%')],
            'Every phone carries the country code, which the phone match rule needs'
        );
    }

    @IsTest
    static void runIsRepeatable() {
        SeedData.run();
        Set<Id> firstRunOrders = new Map<Id, Order>([SELECT Id FROM Order]).keySet();

        Test.startTest();
        SeedData.run();
        Test.stopTest();

        Assert.areEqual(
            3,
            [SELECT COUNT() FROM Account WHERE Partner_Code__c != NULL],
            'Accounts are updated, not duplicated'
        );
        Assert.areEqual(6, [SELECT COUNT() FROM Contact WHERE Account.Partner_Code__c != NULL]);
        Assert.areEqual(8, [SELECT COUNT() FROM Product2 WHERE ProductCode LIKE :(SeedData.PRODUCT_CODE_PREFIX + '%')]);
        Assert.areEqual(1, [SELECT COUNT() FROM Pricebook2 WHERE Name = :SeedData.PRICE_BOOK_NAME]);
        Assert.areEqual(16, [SELECT COUNT() FROM Stock_Level__c]);
        Assert.areEqual(33, [SELECT COUNT() FROM Order], 'Orders are rebuilt, not appended');
        Assert.areEqual(0, [SELECT COUNT() FROM Order WHERE Id IN :firstRunOrders], 'Old orders are gone');
        Assert.areEqual(6, [SELECT COUNT() FROM Return_Request__c]);
    }
}
