/**
 * Data Cloud is replaced by FakeSegments and the partner insights by sfsqlquery.SqlTester mocks; accounts and tasks
 * are real records.
 */
@IsTest
public class RiskyPartnerFollowUpServiceTest {
    public class FakeSegments implements RiskyPartnerFollowUpService.Segments {
        public Set<Id> members = new Set<Id>();
        public String publishStatus = 'SUCCESS';
        public Boolean exists = true;
        public List<String> published = new List<String>();
        public Boolean failPublish = false;

        public SegmentSelector.SegmentInfo find(String apiName) {
            if (!exists) {
                return null;
            }
            SegmentSelector.SegmentInfo info = new SegmentSelector.SegmentInfo();
            info.segmentId = '1sg000000000001AAA';
            info.membershipTable = 'Account_SM_1__dlm';
            info.publishStatus = publishStatus;
            return info;
        }
        public Set<Id> memberIds(SegmentSelector.SegmentInfo segment) {
            return new Set<Id>(members);
        }
        public void publish(String segmentId) {
            if (failPublish) {
                throw new IllegalArgumentException('a publish is already in progress');
            }
            published.add(segmentId);
        }
    }

    private static List<Account> partners() {
        List<Account> accounts = new List<Account>{
            new Account(Name = 'Kestrel Test Supply'),
            new Account(Name = 'Borealis Test Tools')
        };
        insert accounts;
        return accounts;
    }

    @IsTest
    static void givesTheOwnerATaskForEachPartnerInTheSegment() {
        List<Account> accounts = partners();
        FakeSegments fake = new FakeSegments();
        fake.members.add(accounts[0].Id);
        RiskyPartnerFollowUpService.segments = fake;
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.row(accounts[0].Id, 7, 6940.75, 2, 1, 1, 1) }
        );

        List<Task> created = RiskyPartnerFollowUpService.run().tasks;

        Assert.areEqual(1, created.size());
        Task task = [
            SELECT WhatId, OwnerId, Subject, Description, Status, Priority
            FROM Task
            WHERE Id = :created[0].Id
        ];
        Assert.areEqual(accounts[0].Id, task.WhatId);
        Assert.areEqual(UserInfo.getUserId(), task.OwnerId, 'the account owner gets the task');
        Assert.areEqual('Risky partner follow-up: Kestrel Test Supply', task.Subject);
        Assert.isTrue(task.Description.contains('3 return request(s), 1 still open'), task.Description);
        Assert.areEqual('Not Started', task.Status);
        Assert.areEqual('High', task.Priority);
    }

    @IsTest
    static void asksOnlyOnceWhileThePartnerStaysInTheSegment() {
        List<Account> accounts = partners();
        insert new Task(
            WhatId = accounts[0].Id,
            Subject = RiskyPartnerFollowUpService.SUBJECT_PREFIX + accounts[0].Name,
            Status = 'Completed'
        );
        FakeSegments fake = new FakeSegments();
        fake.members.addAll(new Set<Id>{ accounts[0].Id, accounts[1].Id });
        RiskyPartnerFollowUpService.segments = fake;
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.rowWithoutReturns(accounts[1].Id, 4, 400, 45) }
        );

        List<Task> created = RiskyPartnerFollowUpService.run().tasks;

        Assert.areEqual(1, created.size(), 'a partner with a follow-up in the last 30 days is skipped');
        Assert.areEqual(accounts[1].Id, created[0].WhatId);
        Assert.isTrue(
            created[0].Description.contains('about 45 day(s) ago; 0 return request(s)'),
            created[0].Description
        );
    }

    @IsTest
    static void createsNothingWithoutMembersOrSegment() {
        FakeSegments fake = new FakeSegments();
        RiskyPartnerFollowUpService.segments = fake;
        RiskyPartnerFollowUpService.RunResult empty = RiskyPartnerFollowUpService.run();
        Assert.areEqual(0, empty.tasks.size(), 'an empty segment');
        Assert.isTrue(empty.published, 'an empty segment is still published for the next run');

        fake.exists = false;
        RiskyPartnerFollowUpService.RunResult missing = RiskyPartnerFollowUpService.run();
        Assert.areEqual(0, missing.tasks.size(), 'no segment');
        Assert.isFalse(missing.published);
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Subject LIKE 'Risky partner follow-up%']);
    }

    @IsTest
    static void writesAPartnerWithoutOrdersAsSuch() {
        Account partner = new Account(Id = DstDmlFake.fakeId(Account.SObjectType), Name = 'New Partner');
        PartnerSummaryService.SummaryResult summary = new PartnerSummaryService.SummaryResult();
        summary.success = true;

        Task task = RiskyPartnerFollowUpService.taskFor(partner, summary);

        Assert.isTrue(task.Description.contains('No activated order yet.'), task.Description);
    }

    @IsTest
    static void publishesTheSegmentUnlessAPublishIsGoing() {
        FakeSegments fake = new FakeSegments();
        RiskyPartnerFollowUpService.segments = fake;

        Assert.isTrue(RiskyPartnerFollowUpService.run().published);
        Assert.areEqual(new List<String>{ '1sg000000000001AAA' }, fake.published);

        fake.publishStatus = 'PUBLISHING';
        Assert.isFalse(RiskyPartnerFollowUpService.run().published);
        Assert.areEqual(1, fake.published.size());
    }

    @IsTest
    static void keepsTheTasksWhenThePublishFails() {
        List<Account> accounts = partners();
        FakeSegments fake = new FakeSegments();
        fake.members.add(accounts[0].Id);
        fake.failPublish = true;
        RiskyPartnerFollowUpService.segments = fake;
        PartnerInsightMocks.mockSqlRows(
            new List<List<Object>>{ PartnerInsightMocks.row(accounts[0].Id, 7, 6940.75, 2, 1, 1, 1) }
        );

        RiskyPartnerFollowUpService.RunResult result = RiskyPartnerFollowUpService.run();

        Assert.isFalse(result.published);
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :accounts[0].Id]);
    }
}
