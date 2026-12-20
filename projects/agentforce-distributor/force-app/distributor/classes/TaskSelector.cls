/**
 * Queries on Task. Every query runs in user mode, so the caller's record and field access applies.
 */
public inherited sharing class TaskSelector {
    /**
     * @return the records among whatIds that have a task whose subject starts with subjectPrefix, created at or after
     *         since, open or closed
     */
    public static Set<Id> selectWhatIdsWithSubjectSince(Set<Id> whatIds, String subjectPrefix, Datetime since) {
        Set<Id> found = new Set<Id>();
        if (whatIds == null || whatIds.isEmpty()) {
            return found;
        }
        String subjectPattern = subjectPrefix + '%';
        for (Task task : [
            SELECT WhatId
            FROM Task
            WHERE WhatId IN :whatIds AND Subject LIKE :subjectPattern AND CreatedDate >= :since
            WITH USER_MODE
        ]) {
            found.add(task.WhatId);
        }
        return found;
    }
}
