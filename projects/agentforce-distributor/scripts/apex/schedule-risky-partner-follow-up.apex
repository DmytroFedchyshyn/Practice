// Schedules RiskyPartnerFollowUpJob every hour at minute 35, after RefreshCalculatedInsightsJob at minute 5 (D-88),
// as the user who runs this script.
// Run once: sf apex run --file scripts/apex/schedule-risky-partner-follow-up.apex -o <org>
// Stop it: Setup -> Scheduled Jobs -> Risky partner follow-up -> Del, or System.abortJob with its CronTrigger Id.
String name = 'Risky partner follow-up';
List<CronTrigger> existing = [SELECT Id FROM CronTrigger WHERE CronJobDetail.Name = :name LIMIT 1];
if (!existing.isEmpty()) {
    System.debug('Already scheduled: ' + existing[0].Id);
} else {
    System.debug('Scheduled: ' + System.schedule(name, '0 35 * * * ?', new RiskyPartnerFollowUpJob()));
}
