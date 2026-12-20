/**
 * Runs the project's calculated insights, because a Developer Edition org ignores their schedules and creating an
 * insight does not run it (OQ-6). Scheduled hourly by scripts/apex/schedule-insight-refresh.apex.
 *
 * Each insight is started on its own, so one that fails (for example because a run is still going) does not stop
 * the others; failures go to the debug log. Data Cloud skips a run when the source data has not changed.
 */
public with sharing class RefreshCalculatedInsightsJob implements Schedulable {
    @TestVisible
    private static final List<String> INSIGHTS = new List<String>{
        'ERP_Stock_By_Product__cio',
        'Partner_Order_Summary__cio',
        'Partner_Return_Summary__cio',
        'Partner_Person_Risk__cio'
    };

    /** Starts one insight run; a seam so that tests do not call Data Cloud. */
    public interface Runner {
        void run(String insightApiName);
    }

    private class ConnectApiRunner implements Runner {
        public void run(String insightApiName) {
            ConnectApi.CdpCalculatedInsight.runCalculatedInsight(insightApiName);
        }
    }

    @TestVisible
    private static Runner runner = new ConnectApiRunner();

    public void execute(SchedulableContext context) {
        refresh();
    }

    /** @return the API names of the insights whose run was started */
    @TestVisible
    private static List<String> refresh() {
        List<String> started = new List<String>();
        for (String insight : INSIGHTS) {
            try {
                runner.run(insight);
                started.add(insight);
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'Calculated insight ' + insight + ' not started: ' + e.getMessage());
            }
        }
        return started;
    }
}
