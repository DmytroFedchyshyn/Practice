@IsTest
private class ErpOrderServiceTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    private static List<ErpOrderService.OrderOutcome> place(List<ErpOrderService.OrderInput> inputs) {
        List<ErpOrderService.OrderOutcome> outcomes;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            outcomes = ErpOrderService.placeOrders(inputs);
            Test.stopTest();
        }
        return outcomes;
    }

    private static ErpOrderService.OrderInput borealis(String purchaseOrder, String lines, Boolean confirmed) {
        return new ErpOrderService.OrderInput(
            DistributorTestData.partnerId('BOR-001'),
            purchaseOrder,
            lines,
            confirmed
        );
    }

    @IsTest
    static void simulatesFirstWithProductsMatchedAndMerged() {
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders/simulate',
                200,
                null,
                new List<List<Object>>{
                    new List<Object>{ 'DST-1001', 3, 129.00 },
                    new List<Object>{ 'DST-3001', 10, 18.75 }
                },
                36654.10
            );
        Test.setMock(HttpCalloutMock.class, mock);

        ErpOrderService.OrderOutcome outcome = place(
            new List<ErpOrderService.OrderInput>{ borealis('PO-7', '2 x drill; 10 x screws; 1 x DST-1001', false) }
        )[0];

        Assert.isTrue(outcome.success, outcome.message);
        Assert.areEqual(ErpOrderService.SIMULATED, outcome.status);
        Assert.isNull(outcome.orderNumber);
        Assert.areEqual(574.5, outcome.totalAmount);
        Assert.areEqual('Cordless Drill 18V', outcome.lines[0].productName);
        Assert.areEqual(
            'Order PO-7 would total 574.50 EUR, leaving 36654.10 EUR of credit. Nothing is ordered yet: shall I place it?',
            outcome.message
        );

        HttpRequest sent = mock.requests[0];
        Assert.isTrue(sent.getEndpoint().endsWith('/sales-orders/simulate'));
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(sent.getBody());
        Assert.areEqual('BOR-001', body.get('partnerCode'), 'The partner code comes from the account');
        List<Object> lines = (List<Object>) body.get('lines');
        Assert.areEqual(2, lines.size(), 'The drill named twice is one line');
        Assert.areEqual(3, ((Map<String, Object>) lines[0]).get('quantity'));
    }

    @IsTest
    static void createsOnConfirmationWithTheKeyOfThePurchaseOrder() {
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders',
                201,
                'SO-261218-AAAAA',
                new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                null
            );
        Test.setMock(HttpCalloutMock.class, mock);

        ErpOrderService.OrderOutcome outcome = place(
            new List<ErpOrderService.OrderInput>{ borealis(' PO-7 ', '2 x DST-1001', true) }
        )[0];

        Assert.isTrue(outcome.success, outcome.message);
        Assert.areEqual(ErpOrderService.CREATED, outcome.status);
        Assert.areEqual('SO-261218-AAAAA', outcome.orderNumber);
        Assert.areEqual(
            'Order SO-261218-AAAAA is placed in the ERP for purchase order PO-7, total 258.00 EUR.',
            outcome.message
        );
        Assert.areEqual(ErpOrderRules.idempotencyKey('BOR-001', 'PO-7'), mock.requests[0].getHeader('Idempotency-Key'));
    }

    @IsTest
    static void tellsTheErpWhoPlacedItAndLeavesATask() {
        Id borealis = DistributorTestData.partnerId('BOR-001');
        Id olena = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders',
                201,
                'SO-261218-AAAAA',
                new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                null
            );
        Test.setMock(HttpCalloutMock.class, mock);

        ErpOrderService.OrderOutcome outcome = place(
            new List<ErpOrderService.OrderInput>{ borealis('PO-7', '2 x DST-1001', true).placedBy(olena, 'Telegram') }
        )[0];

        Assert.areEqual(ErpOrderService.CREATED, outcome.status, outcome.message);
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(mock.requests[0].getBody());
        Assert.areEqual('Telegram', body.get('channel'));
        Map<String, Object> placedBy = (Map<String, Object>) body.get('placedBy');
        Assert.areEqual(String.valueOf(olena), placedBy.get('contactId'));
        Assert.areEqual('Olena Hrytsenko', placedBy.get('name'));

        Task task = [SELECT WhoId, WhatId, Subject, Description, Status FROM Task];
        Assert.areEqual(olena, task.WhoId);
        Assert.areEqual(borealis, task.WhatId);
        Assert.areEqual('ERP order SO-261218-AAAAA via Telegram', task.Subject);
        Assert.areEqual('Completed', task.Status);
        Assert.isTrue(
            task.Description.startsWith('Placed by Olena Hrytsenko through the partner service agent in Telegram.'),
            task.Description
        );
        Assert.isTrue(task.Description.contains('PO-7'), task.Description);
    }

    @IsTest
    static void leavesOutAContactOfAnotherPartnerAndAChannelThatIsNoMessenger() {
        Id iryna = DistributorTestData.contactId('iryna.savchuk@kestrel.example.com');
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders',
                201,
                'SO-261218-BBBBB',
                new List<List<Object>>{ new List<Object>{ 'DST-1001', 1, 129.00 } },
                null
            );
        Test.setMock(HttpCalloutMock.class, mock);

        place(new List<ErpOrderService.OrderInput>{ borealis('PO-8', '1 x DST-1001', true).placedBy(iryna, 'Fax') });

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(mock.requests[0].getBody());
        Assert.isFalse(body.containsKey('channel'), 'Fax is no messenger');
        Assert.isFalse(body.containsKey('placedBy'), 'Iryna works for another partner');
        Task task = [SELECT WhoId, Subject FROM Task];
        Assert.isNull(task.WhoId);
        Assert.areEqual('ERP order SO-261218-BBBBB via the partner service agent', task.Subject);
    }

    @IsTest
    static void leavesNoTaskForASimulationOrAReplay() {
        Id olena = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .order(
                    '/sales-orders/simulate',
                    200,
                    null,
                    new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                    36000
                )
                .order(
                    '/sales-orders',
                    200,
                    'SO-261218-AAAAA',
                    new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                    null
                )
        );

        List<ErpOrderService.OrderOutcome> outcomes = place(
            new List<ErpOrderService.OrderInput>{
                borealis('PO-7', '2 x DST-1001', false).placedBy(olena, 'Telegram'),
                borealis('PO-7', '2 x DST-1001', true).placedBy(olena, 'Telegram')
            }
        );

        Assert.areEqual(ErpOrderService.SIMULATED, outcomes[0].status);
        Assert.areEqual(ErpOrderService.ALREADY_CREATED, outcomes[1].status);
        Assert.areEqual(0, [SELECT COUNT() FROM Task]);
    }

    @IsTest
    static void sendsTheRequestedDeliveryDayAndRefusesOneTheErpCannotTake() {
        String day = String.valueOf(Date.today().addDays(4));
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders',
                201,
                'SO-261218-CCCCC',
                new List<List<Object>>{ new List<Object>{ 'DST-1001', 1, 129.00 } },
                null
            );
        Test.setMock(HttpCalloutMock.class, mock);

        List<ErpOrderService.OrderOutcome> outcomes = place(
            new List<ErpOrderService.OrderInput>{
                borealis('PO-9', '1 x DST-1001', true).deliverOn(day),
                borealis('PO-10', '1 x DST-1001', true).deliverOn('next week')
            }
        );

        Assert.areEqual(ErpOrderService.CREATED, outcomes[0].status, outcomes[0].message);
        Assert.isTrue(outcomes[0].message.endsWith(', with delivery requested for ' + day + '.'), outcomes[0].message);
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(mock.requests[0].getBody());
        Assert.areEqual(day, body.get('requestedDeliveryDate'));
        Assert.isTrue([SELECT Description FROM Task].Description.contains('delivery requested for ' + day));
        Assert.areEqual('INVALID_DELIVERY_DATE', outcomes[1].errorCode);
        Assert.areEqual(1, mock.requests.size(), 'A day the ERP cannot take never reaches it');
    }

    @IsTest
    static void saysWhenThePurchaseOrderWasAlreadyPlaced() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .order(
                    '/sales-orders',
                    200,
                    'SO-261218-AAAAA',
                    new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                    null
                )
        );

        ErpOrderService.OrderOutcome outcome = place(
            new List<ErpOrderService.OrderInput>{ borealis('PO-7', '2 x DST-1001', true) }
        )[0];

        Assert.isTrue(outcome.success);
        Assert.areEqual(ErpOrderService.ALREADY_CREATED, outcome.status);
        Assert.isTrue(outcome.message.contains('did not order it a second time'), outcome.message);
    }

    @IsTest
    static void refusesBeforeCallingTheErp() {
        ErpCalloutMock mock = new ErpCalloutMock();
        Test.setMock(HttpCalloutMock.class, mock);

        List<ErpOrderService.OrderOutcome> outcomes = place(
            new List<ErpOrderService.OrderInput>{
                new ErpOrderService.OrderInput(null, 'PO-7', '1 x drill', false),
                borealis('', '1 x drill', false),
                borealis('PO-7', 'a drill please', false),
                borealis('PO-7', '1 x unicorn', false),
                borealis('PO-7', '1 x er', false)
            }
        );

        Assert.areEqual('MISSING_ACCOUNT', outcomes[0].errorCode);
        Assert.areEqual('PURCHASE_ORDER_REQUIRED', outcomes[1].errorCode);
        Assert.areEqual('INVALID_LINES', outcomes[2].errorCode);
        Assert.areEqual('PRODUCT_NOT_FOUND', outcomes[3].errorCode);
        Assert.areEqual('AMBIGUOUS_PRODUCT', outcomes[4].errorCode);
        Assert.isTrue(outcomes[4].message.contains('DST-'), outcomes[4].message);
        Assert.areEqual(0, mock.requests.size(), 'Nothing reaches the ERP');
    }

    @IsTest
    static void passesOnTheErpsRefusals() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .refusal(
                    '/sales-orders/simulate',
                    409,
                    'CREDIT_LIMIT_EXCEEDED',
                    'The order total 2140.00 EUR exceeds the available credit of 21.60 EUR.'
                )
                .refusal('/sales-orders', 422, 'IDEMPOTENCY_KEY_REUSED', 'Used for a different order.')
        );

        List<ErpOrderService.OrderOutcome> outcomes = place(
            new List<ErpOrderService.OrderInput>{
                borealis('PO-8', '10 x hammer', false),
                borealis('PO-7', '9 x DST-1001', true)
            }
        );

        Assert.areEqual('CREDIT_LIMIT_EXCEEDED', outcomes[0].errorCode);
        Assert.isTrue(outcomes[0].message.contains('21.60 EUR'), outcomes[0].message);
        Assert.isTrue(
            outcomes[0].message.contains('Ordered: 10 x Rotary Hammer SDS-Plus (DST-1003).'),
            'The refusal names the products as the catalogue does: ' + outcomes[0].message
        );
        Assert.areEqual('PURCHASE_ORDER_ALREADY_USED', outcomes[1].errorCode);
        Assert.isTrue(outcomes[1].message.contains('PO-7'), outcomes[1].message);
    }

    @IsTest
    static void tellsThePartnerToAskAgainWhenACreateTimesOut() {
        Test.setMock(HttpCalloutMock.class, new ErpCalloutMock().throwing());

        List<ErpOrderService.OrderOutcome> outcomes = place(
            new List<ErpOrderService.OrderInput>{
                borealis('PO-7', '2 x DST-1001', true),
                borealis('PO-7', '2 x DST-1001', false)
            }
        );

        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, outcomes[0].errorCode);
        Assert.isTrue(outcomes[0].message.contains('same purchase order number'), outcomes[0].message);
        Assert.areEqual(
            ErpMessages.forFailure(ErpClient.ERP_UNAVAILABLE),
            outcomes[1].message,
            'A simulation has nothing to check'
        );
    }

    @IsTest
    static void hidesRefusalsThePartnerCannotFix() {
        ErpClient.OrderResult invalid = new ErpClient.OrderResult();
        invalid.errorCode = 'INVALID_REQUEST';
        ErpClient.OrderResult blocked = new ErpClient.OrderResult();
        blocked.errorCode = 'PARTNER_BLOCKED';
        ErpClient.OrderResult busy = new ErpClient.OrderResult();
        busy.errorCode = ErpClient.ERP_BUSY;

        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, ErpOrderService.refusalFor(invalid, 'PO-7', true).errorCode);
        Assert.areEqual(ErpMessages.blocked(), ErpOrderService.refusalFor(blocked, 'PO-7', false).message);
        Assert.areEqual(
            ErpMessages.forFailure(ErpClient.ERP_BUSY),
            ErpOrderService.refusalFor(busy, 'PO-7', true).message
        );
    }
}
