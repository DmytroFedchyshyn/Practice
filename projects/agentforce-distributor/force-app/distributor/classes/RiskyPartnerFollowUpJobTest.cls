@IsTest
private class RiskyPartnerFollowUpJobTest {
    @IsTest
    static void createsTasksAndPublishesWhenScheduled() {
        Account partner = new Account(Name = 'Kestrel Test Supply');
        insert partner;
        RiskyPartnerFollowUpServiceTest.FakeSegments fake = new RiskyPartnerFollowUpServiceTest.FakeSegments();
        fake.members.add(partner.Id);
        RiskyPartnerFollowUpService.segments = fake;
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.row(partner.Id, 7, 6940.75, 40, 1, 1, 1) }
        );

        Test.startTest();
        System.schedule('Risky partner follow-up test', '0 35 * * * ?', new RiskyPartnerFollowUpJob());
        Test.stopTest();

        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :partner.Id]);
        Assert.areEqual(1, fake.published.size());
    }

    private class BrokenSegments implements RiskyPartnerFollowUpService.Segments {
        public SegmentSelector.SegmentInfo find(String apiName) {
            throw new IllegalArgumentException('Data Cloud is not reachable');
        }
        public Set<Id> memberIds(SegmentSelector.SegmentInfo segment) {
            return new Set<Id>();
        }
        public void publish(String segmentId) {
            return;
        }
    }

    @IsTest
    static void keepsRunningWhenDataCloudFails() {
        RiskyPartnerFollowUpService.segments = new BrokenSegments();

        Test.startTest();
        new RiskyPartnerFollowUpJob().execute(null);
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Subject LIKE 'Risky partner follow-up%']);
    }
}
