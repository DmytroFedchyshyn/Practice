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
}
