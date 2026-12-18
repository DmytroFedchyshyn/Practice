@IsTest
private class RefreshCalculatedInsightsJobTest {
    private class RecordingRunner implements RefreshCalculatedInsightsJob.Runner {
        List<String> runs = new List<String>();
        String failingInsight;

        public void run(String insightApiName) {
            runs.add(insightApiName);
            if (insightApiName == failingInsight) {
                throw new IllegalArgumentException('a run is already in progress');
            }
        }
    }

    @IsTest
    static void startsEveryInsightWhenScheduled() {
        RecordingRunner runner = new RecordingRunner();
        RefreshCalculatedInsightsJob.runner = runner;

        Test.startTest();
        System.schedule('Refresh calculated insights test', '0 0 * * * ?', new RefreshCalculatedInsightsJob());
        Test.stopTest();

        Assert.areEqual(RefreshCalculatedInsightsJob.INSIGHTS, runner.runs);
    }

    @IsTest
    static void goesOnWhenOneInsightFails() {
        RecordingRunner runner = new RecordingRunner();
        runner.failingInsight = RefreshCalculatedInsightsJob.INSIGHTS[0];
        RefreshCalculatedInsightsJob.runner = runner;

        List<String> started = RefreshCalculatedInsightsJob.refresh();

        Assert.areEqual(RefreshCalculatedInsightsJob.INSIGHTS.size(), runner.runs.size(), 'every insight is tried');
        Assert.isFalse(started.contains(runner.failingInsight));
    }
}
