/**
 * Gives the account owner a follow-up task for each partner in the Risky Partners segment (D-88), so the segment
 * reaches the people who can act on it. The partner-facing agent is left out on purpose: a partner is not told that
 * they are thought risky.
 *
 * A partner gets one task per QUIET_DAYS, open or closed, so a partner who stays in the segment is not asked about
 * every hour. Members are read as of the segment's last publish, and each run starts the next publish.
 */
public with sharing class RiskyPartnerFollowUpService {
    @TestVisible
    private static final String SEGMENT_API_NAME = 'Risky_Partners';
    @TestVisible
    private static final String SUBJECT_PREFIX = 'Risky partner follow-up: ';
    @TestVisible
    private static final Integer QUIET_DAYS = 30;
    private static final Integer DAYS_TO_ACT = 2;

    /** The calls to Data Cloud; a seam so that tests do not call it. */
    public interface Segments {
        SegmentSelector.SegmentInfo find(String apiName);
        Set<Id> memberIds(SegmentSelector.SegmentInfo segment);
        void publish(String segmentId);
    }

    private class DataCloudSegments implements Segments {
        public SegmentSelector.SegmentInfo find(String apiName) {
            return SegmentSelector.selectByApiName(apiName);
        }
        public Set<Id> memberIds(SegmentSelector.SegmentInfo segment) {
            return SegmentSelector.selectMemberIds(segment);
        }
        public void publish(String segmentId) {
            ConnectApi.CdpSegment.executePublishAdhoc(segmentId);
        }
    }

    @TestVisible
    private static Segments segments = new DataCloudSegments();

    private static DstDml dml = DstDmlProvider.get();

    public class RunResult {
        /** One per partner that is in the segment and had no follow-up in the last QUIET_DAYS. */
        public List<Task> tasks = new List<Task>();
        /** True when a new publish of the segment was started for the next run. */
        public Boolean published = false;
    }

    /**
     * Creates the follow-up tasks from the members of the last publish, then leaves a new publish started for the next
     * run. Every call to Data Cloud comes before the tasks are written: a callout after uncommitted DML is refused.
     * A publish is skipped while one is still going, since a second request then fails.
     */
    public static RunResult run() {
        RunResult result = new RunResult();
        SegmentSelector.SegmentInfo segment = segments.find(SEGMENT_API_NAME);
        if (segment == null) {
            System.debug(LoggingLevel.ERROR, 'Segment ' + SEGMENT_API_NAME + ' not found');
            return result;
        }
        Set<Id> newMembers = segments.memberIds(segment);
        newMembers.removeAll(
            TaskSelector.selectWhatIdsWithSubjectSince(newMembers, SUBJECT_PREFIX, Datetime.now().addDays(-QUIET_DAYS))
        );
        Map<Id, Account> accounts = AccountSelector.selectOwnersByIds(newMembers);
        List<Id> accountIds = new List<Id>(accounts.keySet());
        List<PartnerSummaryService.SummaryResult> summaries = accountIds.isEmpty()
            ? new List<PartnerSummaryService.SummaryResult>()
            : PartnerSummaryService.getSummaries(accountIds);

        if (segment.publishStatus != 'PUBLISHING') {
            try {
                segments.publish(segment.segmentId);
                result.published = true;
            } catch (Exception e) {
                // The tasks do not depend on the publish; the next run tries again.
                System.debug(LoggingLevel.ERROR, 'Segment ' + SEGMENT_API_NAME + ' not published: ' + e.getMessage());
            }
        }

        for (Integer i = 0; i < accountIds.size(); i++) {
            result.tasks.add(taskFor(accounts.get(accountIds[i]), summaries[i]));
        }
        if (!result.tasks.isEmpty()) {
            dml.insertAll(result.tasks, DstDmlMode.USER);
        }
        return result;
    }

    @TestVisible
    private static Task taskFor(Account partner, PartnerSummaryService.SummaryResult summary) {
        String figures = '';
        if (summary.success && summary.hasOrders) {
            figures =
                ' Last activated order about ' +
                summary.daysSinceLastOrder +
                ' day(s) ago; ' +
                summary.returnCount +
                ' return request(s), ' +
                summary.openCount +
                ' still open.';
        } else if (summary.success) {
            figures = ' No activated order yet.';
        }
        return new Task(
            WhatId = partner.Id,
            OwnerId = partner.OwnerId,
            Subject = (SUBJECT_PREFIX + partner.Name).left(255),
            Description = 'The partner is in the Risky Partners segment: no activated order for more than 30 days, ' +
                'or three or more return requests.' +
                figures +
                ' Get in touch and find out why.',
            Status = 'Not Started',
            Priority = 'High',
            ActivityDate = Date.today().addDays(DAYS_TO_ACT)
        );
    }
}
