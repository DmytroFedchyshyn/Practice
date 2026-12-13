@IsTest
private class ErpStockSelectorTest {
    @IsTest
    static void readsTypedRowsGroupedByProduct() {
        ErpStockMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null),
                ErpStockMocks.row('DST-2002', 'CEN', 0, 0, 40, Date.newInstance(2026, 12, 2))
            }
        );

        Map<String, List<ErpStockSelector.ErpStockRow>> byProduct = ErpStockSelector.selectByProductCodes(
            new Set<String>{ 'DST-1001', 'DST-2002' }
        );

        Assert.areEqual(2, byProduct.size());
        ErpStockSelector.ErpStockRow drill = byProduct.get('DST-1001')[0];
        Assert.areEqual('CEN', drill.warehouseCode);
        Assert.areEqual(210, drill.available);
        Assert.isNull(drill.nextDelivery);
        ErpStockSelector.ErpStockRow wrench = byProduct.get('DST-2002')[0];
        Assert.areEqual(40, wrench.incoming);
        Assert.areEqual(Date.newInstance(2026, 12, 2), wrench.nextDelivery);
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 25, 6, 0, 0), wrench.exportedAt);
    }

    @IsTest
    static void queriesNothingForNoCodes() {
        Assert.isTrue(ErpStockSelector.selectByProductCodes(new Set<String>()).isEmpty());
        Assert.isTrue(ErpStockSelector.selectByProductCodesWithCdpQuery(new Set<String>()).isEmpty());
    }

    @IsTest
    static void mapsCdpQueryRowsByColumnPosition() {
        ConnectApi.CdpQueryOutputV2 output = ErpStockMocks.cdpQueryOutput(
            new List<List<Object>>{ ErpStockMocks.row('DST-2002', 'CEN', 0, 0, 40, Date.newInstance(2026, 12, 2)) }
        );

        ErpStockSelector.ErpStockRow row = ErpStockSelector.fromCdpQuery(output).get('DST-2002')[0];

        Assert.areEqual('CEN', row.warehouseCode);
        Assert.areEqual(40, row.incoming);
        Assert.areEqual(0, row.available);
        Assert.areEqual(Date.newInstance(2026, 12, 2), row.nextDelivery);
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 25, 6, 0, 0), row.exportedAt);
    }

    @IsTest
    static void readsTheDatetimeTextThatCdpQueryReturns() {
        List<Object> values = ErpStockMocks.row('DST-1003', 'CEN', 8, 8, 0, null);
        values[7] = '2026-11-25 06:00:00.000 UTC';

        ErpStockSelector.ErpStockRow row = ErpStockSelector.fromCdpQuery(
                ErpStockMocks.cdpQueryOutput(new List<List<Object>>{ values })
            )
            .get('DST-1003')[0];

        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 25, 6, 0, 0), row.exportedAt);
    }

    @IsTest
    static void returnsNoRowsForAnEmptyCdpQueryOutput() {
        Assert.isTrue(ErpStockSelector.fromCdpQuery(new ConnectApi.CdpQueryOutputV2()).isEmpty());
    }

    @IsTest
    static void writesOnlyWellFormedCodesIntoCdpQuerySql() {
        Assert.areEqual('\'DST-1001\'', ErpStockSelector.quotedCodes(new Set<String>{ 'DST-1001' }));
        try {
            ErpStockSelector.quotedCodes(new Set<String>{ 'DST-1001\' OR \'1\'=\'1' });
            Assert.fail('A code with SQL in it must be refused');
        } catch (IllegalArgumentException e) {
            Assert.isTrue(e.getMessage().startsWith('Not a product code'), e.getMessage());
        }
    }
}
