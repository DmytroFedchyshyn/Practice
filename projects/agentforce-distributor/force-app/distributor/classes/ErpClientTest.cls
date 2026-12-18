@IsTest
private class ErpClientTest {
    @IsTest
    static void readsTheCreditPositionThroughTheNamedCredential() {
        ErpCalloutMock mock = new ErpCalloutMock().credit('BOR-001', 50000, 12400, false);
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        ErpClient.CreditPosition position = ErpClient.getCreditPositions(new Set<String>{ 'BOR-001' }).get('BOR-001');
        Test.stopTest();

        Assert.isTrue(position.success);
        Assert.areEqual(200, position.httpStatus);
        Assert.areEqual('EUR', position.currencyCode);
        Assert.areEqual(50000, position.creditLimit);
        Assert.areEqual(12400, position.openBalance);
        Assert.areEqual(37600, position.availableCredit);
        Assert.isFalse(position.blocked);

        HttpRequest sent = mock.requests[0];
        Assert.areEqual('GET', sent.getMethod());
        Assert.areEqual('callout:Distributor_ERP/partners/BOR-001/credit', sent.getEndpoint());
        Assert.isNull(sent.getHeader('Authorization'), 'The Named Credential adds the token, not the code');
    }

    @IsTest
    static void mapsEveryErrorStatusToACode() {
        Assert.isNull(ErpClient.errorCodeFor(200));
        Assert.areEqual(ErpClient.PARTNER_NOT_IN_ERP, ErpClient.errorCodeFor(404));
        Assert.areEqual(ErpClient.ERP_BUSY, ErpClient.errorCodeFor(429));
        Assert.areEqual(ErpClient.ERP_BUSY, ErpClient.errorCodeFor(503));
        Assert.areEqual(ErpClient.ERP_ACCESS_DENIED, ErpClient.errorCodeFor(401));
        Assert.areEqual(ErpClient.ERP_ACCESS_DENIED, ErpClient.errorCodeFor(403));
        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, ErpClient.errorCodeFor(500));
    }

    @IsTest
    static void returnsTheCodeOfAnErrorAnswer() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock().answer('/partners/BOR-001/credit', 503, '{"message":"Service Unavailable"}')
        );

        Test.startTest();
        ErpClient.CreditPosition position = ErpClient.getCreditPositions(new Set<String>{ 'BOR-001' }).get('BOR-001');
        Test.stopTest();

        Assert.isFalse(position.success);
        Assert.areEqual(503, position.httpStatus);
        Assert.areEqual(ErpClient.ERP_BUSY, position.errorCode);
    }

    @IsTest
    static void turnsATimeoutIntoUnavailable() {
        Test.setMock(HttpCalloutMock.class, new ErpCalloutMock().throwing());

        Test.startTest();
        ErpClient.CreditPosition position = ErpClient.getCreditPositions(new Set<String>{ 'BOR-001' }).get('BOR-001');
        Test.stopTest();

        Assert.isFalse(position.success);
        Assert.isNull(position.httpStatus);
        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, position.errorCode);
    }

    @IsTest
    static void turnsAnUnreadableAnswerIntoUnavailable() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .answer('/partners/BOR-001/credit', 200, '<html>gateway</html>')
                .answer('/partners/KES-002/credit', 200, '{"currency":"EUR","creditLimit":"lots"}')
        );

        Test.startTest();
        Map<String, ErpClient.CreditPosition> positions = ErpClient.getCreditPositions(
            new Set<String>{ 'BOR-001', 'KES-002' }
        );
        Test.stopTest();

        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, positions.get('BOR-001').errorCode, 'Not JSON');
        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, positions.get('KES-002').errorCode, 'A number that is not one');
        Assert.isFalse(positions.get('KES-002').success);
    }

    private static ErpClient.OrderRequest bor001Order() {
        ErpClient.OrderRequest order = new ErpClient.OrderRequest();
        order.partnerCode = 'BOR-001';
        order.customerReference = 'PO-7';
        order.lines.add(new ErpClient.OrderLine('DST-1001', 2));
        return order;
    }

    @IsTest
    static void simulatesAnOrderWithoutAKey() {
        ErpCalloutMock mock = new ErpCalloutMock()
            .order(
                '/sales-orders/simulate',
                200,
                null,
                new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                37342
            );
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        ErpClient.OrderResult result = ErpClient.simulateOrder(bor001Order());
        Test.stopTest();

        Assert.isTrue(result.success, 'Error code: ' + result.errorCode);
        Assert.isFalse(result.replayed);
        Assert.isNull(result.orderNumber);
        Assert.areEqual(258, result.totalAmount);
        Assert.areEqual(37342, result.availableAfterOrder);
        Assert.areEqual('DST-1001', result.lines[0].productCode);
        Assert.areEqual(129, result.lines[0].unitPrice);

        HttpRequest sent = mock.requests[0];
        Assert.areEqual('POST', sent.getMethod());
        Assert.isNull(sent.getHeader('Idempotency-Key'));
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(sent.getBody());
        Assert.areEqual('BOR-001', body.get('partnerCode'));
        Assert.areEqual('PO-7', body.get('customerReference'));
        Assert.areEqual(1, ((List<Object>) body.get('lines')).size());
    }

    @IsTest
    static void tellsACreatedOrderFromAReplayedOne() {
        List<List<Object>> lines = new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } };
        ErpCalloutMock created = new ErpCalloutMock().order('/sales-orders', 201, 'SO-261218-AAAAA', lines, null);
        ErpCalloutMock replayed = new ErpCalloutMock().order('/sales-orders', 200, 'SO-261218-AAAAA', lines, null);

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, created);
        ErpClient.OrderResult first = ErpClient.createOrder(bor001Order(), 'po-key-0001');
        Test.setMock(HttpCalloutMock.class, replayed);
        ErpClient.OrderResult second = ErpClient.createOrder(bor001Order(), 'po-key-0001');
        Test.stopTest();

        Assert.isTrue(first.success);
        Assert.isFalse(first.replayed);
        Assert.areEqual('SO-261218-AAAAA', first.orderNumber);
        Assert.areEqual('po-key-0001', created.requests[0].getHeader('Idempotency-Key'));
        Assert.isTrue(second.success);
        Assert.isTrue(second.replayed);
    }

    @IsTest
    static void returnsTheErpsOwnCodeForARefusal() {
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

        Test.startTest();
        ErpClient.OrderResult simulated = ErpClient.simulateOrder(bor001Order());
        ErpClient.OrderResult created = ErpClient.createOrder(bor001Order(), 'po-key-0001');
        Test.stopTest();

        Assert.areEqual('CREDIT_LIMIT_EXCEEDED', simulated.errorCode);
        Assert.isTrue(simulated.erpMessage.contains('21.60 EUR'), simulated.erpMessage);
        Assert.areEqual('IDEMPOTENCY_KEY_REUSED', created.errorCode);
        Assert.isFalse(created.success);
    }

    @IsTest
    static void mapsOrderAnswersWithoutAnErpCode() {
        Assert.isNull(ErpClient.orderErrorCodeFor(201, new Map<String, Object>()));
        Map<String, Object> partnerMissing = new Map<String, Object>{
            'error' => new Map<String, Object>{ 'code' => 'PARTNER_NOT_FOUND' }
        };
        Assert.areEqual(ErpClient.PARTNER_NOT_IN_ERP, ErpClient.orderErrorCodeFor(404, partnerMissing));
        Assert.areEqual(
            ErpClient.ERP_BUSY,
            ErpClient.orderErrorCodeFor(503, new Map<String, Object>{ 'message' => 'x' })
        );
        Assert.areEqual(ErpClient.ERP_ACCESS_DENIED, ErpClient.orderErrorCodeFor(403, new Map<String, Object>()));
        Assert.areEqual(
            ErpClient.ERP_UNAVAILABLE,
            ErpClient.orderErrorCodeFor(400, new Map<String, Object>()),
            'No code'
        );
        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, ErpClient.orderErrorCodeFor(500, partnerMissing));
    }

    @IsTest
    static void turnsAGatewayPageIntoTheStatusCode() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .answer('/sales-orders/simulate', 502, '<html>Bad gateway</html>')
                .answer('/sales-orders', 503, '<html>busy</html>')
        );

        Test.startTest();
        ErpClient.OrderResult simulated = ErpClient.simulateOrder(bor001Order());
        ErpClient.OrderResult created = ErpClient.createOrder(bor001Order(), 'po-key-0001');
        Test.stopTest();

        Assert.areEqual(ErpClient.ERP_UNAVAILABLE, simulated.errorCode);
        Assert.areEqual(ErpClient.ERP_BUSY, created.errorCode);
    }
}
