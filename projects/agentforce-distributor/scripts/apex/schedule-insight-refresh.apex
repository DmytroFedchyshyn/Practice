// Schedules RefreshCalculatedInsightsJob every hour at minute 5, as the user who runs this script (OQ-6).
// Run once: sf apex run --file scripts/apex/schedule-insight-refresh.apex -o <org>
// Stop it: Setup -> Scheduled Jobs -> Refresh calculated insights -> Del, or System.abortJob with its CronTrigger Id.
String name = 'Refresh calculated insights';
List<CronTrigger> existing = [SELECT Id FROM CronTrigger WHERE CronJobDetail.Name = :name LIMIT 1];
if (!existing.isEmpty()) {
    System.debug('Already scheduled: ' + existing[0].Id);
} else {
    System.debug('Scheduled: ' + System.schedule(name, '0 5 * * * ?', new RefreshCalculatedInsightsJob()));
}
