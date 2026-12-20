/**
 * Hourly: follow-up tasks for the partners in the Risky Partners segment, then a new publish of the segment for the
 * next run (D-88). A Developer Edition org ignores segment schedules as it does insight schedules (OQ-6), and this
 * runs after RefreshCalculatedInsightsJob in the hour, so the publish sees the latest insight run. Scheduled by
 * scripts/apex/schedule-risky-partner-follow-up.apex.
 *
 * A failure goes to the debug log; the next hour tries again.
 */
public with sharing class RiskyPartnerFollowUpJob implements Schedulable {
    public void execute(SchedulableContext context) {
        try {
            RiskyPartnerFollowUpService.run();
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Risky partner follow-up failed: ' + e.getMessage());
        }
    }
}
