/**
 * All reads of Data Cloud segments (D-88): the segment itself through ConnectApi.CdpSegment, and its current members
 * from the segment's "Latest" membership object.
 *
 * Data Cloud names the membership object when the segment is first published (for example Account_SM_<number>__dlm),
 * so the name is read from the segment instead of being written here. Like the other Data Cloud selectors, it runs as
 * the current user through the default data space.
 */
public inherited sharing class SegmentSelector {
    @TestVisible
    private static final String DATA_SPACE = 'default';

    /** The membership object's name goes into the SQL text, so only a plain DMO name is accepted. */
    private static final Pattern MEMBERSHIP_TABLE_FORMAT = Pattern.compile('[A-Za-z][A-Za-z0-9_]*__dlm');

    public class SegmentInfo {
        public String segmentId;
        public String membershipTable;
        public String publishStatus;
    }

    /** @return the segment with this API name, or null when there is none */
    public static SegmentInfo selectByApiName(String apiName) {
        return fromOutput(ConnectApi.CdpSegment.getSegment(apiName));
    }

    @TestVisible
    private static SegmentInfo fromOutput(ConnectApi.CdpSegmentContainerOutput container) {
        if (container == null || container.segments == null || container.segments.isEmpty()) {
            return null;
        }
        ConnectApi.CdpSegmentOutput segment = container.segments[0];
        SegmentInfo info = new SegmentInfo();
        info.segmentId = segment.marketSegmentId;
        info.membershipTable = segment.segmentMembershipDmo == null ? null : segment.segmentMembershipDmo.latestTable;
        info.publishStatus = segment.publishStatus;
        return info;
    }

    /**
     * Record ids of the segment's members as of its last publish. Empty for a segment that was never published.
     * The membership object keeps the segment's id in 15 characters.
     */
    public static Set<Id> selectMemberIds(SegmentInfo segment) {
        Set<Id> memberIds = new Set<Id>();
        if (segment == null || String.isBlank(segment.membershipTable) || String.isBlank(segment.segmentId)) {
            return memberIds;
        }
        if (!MEMBERSHIP_TABLE_FORMAT.matcher(segment.membershipTable).matches()) {
            throw new IllegalArgumentException('Not a membership object name: ' + segment.membershipTable);
        }
        ConnectApi.QuerySqlInput input = new ConnectApi.QuerySqlInput();
        ConnectApi.QuerySqlParameterItem parameter = new ConnectApi.QuerySqlParameterItem();
        parameter.name = 'segmentId';
        parameter.type = ConnectApi.TypeEnum.VARCHAR;
        parameter.value = segment.segmentId.left(15);
        input.sqlParameters = new List<ConnectApi.QuerySqlParameterItem>{ parameter };
        input.sql = 'SELECT Id__c FROM ' + segment.membershipTable + ' WHERE Segment_Id__c = :segmentId';

        for (sfsqlquery.Row row : sfsqlquery.SqlStatement.create(input, DATA_SPACE).execute()) {
            memberIds.add(Id.valueOf(row.getString('Id__c')));
        }
        return memberIds;
    }
}
