@IsTest
private class SegmentSelectorTest {
    private static SegmentSelector.SegmentInfo segment(String table) {
        SegmentSelector.SegmentInfo info = new SegmentSelector.SegmentInfo();
        info.segmentId = '1sg000000000001AAA';
        info.membershipTable = table;
        return info;
    }

    private static void mockMembers(List<Id> ids) {
        sfsqlquery.SqlTester.clearMocks();
        ConnectApi.QuerySqlMetadataItem column = new ConnectApi.QuerySqlMetadataItem();
        column.name = 'Id__c';
        column.type = ConnectApi.TypeEnum.VARCHAR;
        sfsqlquery.SqlTester.setMockMetadata(new List<ConnectApi.QuerySqlMetadataItem>{ column });
        List<ConnectApi.QuerySqlRow> rows = new List<ConnectApi.QuerySqlRow>();
        for (Id memberId : ids) {
            ConnectApi.QuerySqlRow row = new ConnectApi.QuerySqlRow();
            row.row = new List<Object>{ String.valueOf(memberId) };
            rows.add(row);
        }
        sfsqlquery.SqlTester.setMockRows(rows);
    }

    @IsTest
    static void readsTheMembersOfTheLastPublish() {
        Id kestrel = DstDmlFake.fakeId(Account.SObjectType);
        mockMembers(new List<Id>{ kestrel });

        Set<Id> members = SegmentSelector.selectMemberIds(segment('Account_SM_1797694536708__dlm'));

        Assert.areEqual(new Set<Id>{ kestrel }, members);
    }

    @IsTest
    static void readsNothingForASegmentNeverPublished() {
        Assert.isTrue(SegmentSelector.selectMemberIds(segment(null)).isEmpty());
        Assert.isTrue(SegmentSelector.selectMemberIds(null).isEmpty());
    }

    @IsTest
    static void refusesAMembershipNameThatIsNotAnObjectName() {
        try {
            SegmentSelector.selectMemberIds(segment('Account_SM_1__dlm WHERE 1=1 --'));
            Assert.fail('expected the name to be refused');
        } catch (IllegalArgumentException e) {
            Assert.isTrue(e.getMessage().startsWith('Not a membership object name'), e.getMessage());
        }
    }

    @IsTest
    static void readsTheSegmentIdStatusAndMembershipObject() {
        ConnectApi.CdpSegmentOutput output = new ConnectApi.CdpSegmentOutput();
        output.marketSegmentId = '1sg000000000001AAA';
        output.publishStatus = 'SUCCESS';
        output.segmentMembershipDmo = new ConnectApi.CdpSegmentMembershipTableOutput();
        output.segmentMembershipDmo.latestTable = 'Account_SM_1__dlm';
        ConnectApi.CdpSegmentContainerOutput container = new ConnectApi.CdpSegmentContainerOutput();
        container.segments = new List<ConnectApi.CdpSegmentOutput>{ output };

        SegmentSelector.SegmentInfo info = SegmentSelector.fromOutput(container);

        Assert.areEqual('1sg000000000001AAA', info.segmentId);
        Assert.areEqual('SUCCESS', info.publishStatus);
        Assert.areEqual('Account_SM_1__dlm', info.membershipTable);
        Assert.isNull(SegmentSelector.fromOutput(new ConnectApi.CdpSegmentContainerOutput()), 'no segment');
    }
}
