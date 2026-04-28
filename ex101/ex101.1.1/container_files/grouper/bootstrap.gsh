/** START groovysh.profile imports for development, so don't need manual imports **/
//<editor-fold desc="groovysh.profile">
//:set verbosity QUIET
//:set interpreterMode false

import edu.internet2.middleware.grouper.*
import edu.internet2.middleware.grouper.app.loader.GrouperLoader
import edu.internet2.middleware.grouper.app.loader.OtherJobBase;
import edu.internet2.middleware.grouper.privs.*;
import edu.internet2.middleware.grouper.misc.*;
import edu.internet2.middleware.subject.*
/** END groovysh.profile imports **/

import edu.internet2.middleware.grouper.app.grouperTypes.*
import edu.internet2.middleware.grouper.app.loader.db.Hib3GrouperLoaderLog
import edu.internet2.middleware.grouper.cfg.dbConfig.GrouperDbConfig
import edu.internet2.middleware.subject.provider.SourceManager
import org.quartz.JobKey

GrouperSession gs = GrouperSession.startRootSession()

static void assignObjectTypeForGroup(Group g, String type, String owner=null, String description=null) {
    new GdgTypeGroupSave().
            assignGroup(g).
            assignType(type).
            assignDataOwner(owner).
            assignMemberDescription(description).
            assignSaveMode(SaveMode.INSERT_OR_UPDATE).
            assignReplaceAllSettings(true).
            save()
}

static void assignObjectTypeForStem(Stem s, String type, String owner=null, String description=null) {
    new GdgTypeStemSave().
            assignStem(s).
            assignType(type).
            assignDataOwner(owner).
            assignMemberDescription(description).
            assignSaveMode(SaveMode.INSERT_OR_UPDATE).
            assignReplaceAllSettings(true).
            save()
}

// MySQL sometimes fails due to deadlock. Try a few times before aborting
//     (java.sql.BatchUpdateException: Deadlock found when trying to get lock; try restarting transaction)
static boolean runJobUntilSucceeds(GrouperSession gs, Group group, String jobName, int panic = 3) {
    int countdown = panic
    boolean ranOK = false
    while (!ranOK && countdown-- > 0) {
        try {
            GrouperLoader.runJobOnceForGroup(gs, group)
            ranOK = true
        } catch (Exception e) {
            println "GSH ERROR in ${jobName} (will try ${countdown} more times): ${e.message}"
            Thread.sleep(5000)
        }
    }
    
    if (!ranOK) {
        throw new RuntimeException("Failed to run job ${jobName} after ${panic} tries")
    }
}

// GDG structure
["basis", "ref", "app", "org", "test"].each {
    new StemSave(gs).assignName(it).save()
}

// Special groups for lessons

Group group = new GroupSave(gs).assignName("ref:iam:active").assignCreateParentStemsIfNotExist(true).save()

Group lockedByCiso = new GroupSave(gs).assignName("ref:security:locked_by_ciso").assignCreateParentStemsIfNotExist(true).save()
assignObjectTypeForGroup(lockedByCiso, "ref", "CISO", "Subjects denied access by CISO")

Group closure = new GroupSave(gs).assignName("ref:iam:closure").assignCreateParentStemsIfNotExist(true).save()
assignObjectTypeForGroup(closure, "ref", "IAM", "Accounts in the process of being closed")

Group globalDeny = new GroupSave(gs).assignName("ref:iam:global_deny").assignCreateParentStemsIfNotExist(true).save()
assignObjectTypeForGroup(globalDeny, "ref", "Identity and Access Management", "Global deny group")


// Set property files

import edu.internet2.middleware.grouper.cfg.dbConfig.GrouperDbConfig


def configs = [
        "grouper.text.en.us.properties",
        "grouper.properties",
        "grouper-ui.properties",
        "subject.properties",
        "grouper-loader.properties",
]

configs.each { config ->
    File subjectPropertiesFile = new File("/tmp/ex101/grouper/conf_import/${config}.import")

    def reader = new InputStreamReader(subjectPropertiesFile.newInputStream())

    Properties propertiesToImport = new Properties()
    propertiesToImport.load(reader)

    GrouperDbConfig subjectConfig = new GrouperDbConfig().configFileName(config)

    propertiesToImport.each { prop ->
        int ct = 0
        try {
            subjectConfig.propertyName((String) prop.key).value(prop.value).store()
            println "${config}: ${prop.key} = ${prop.value}"
        } catch (Exception e) {
            //subject config doesn't seem threadsafe, sometimes it is missing the adapter class
            ++ct
            if (ct < 10) {
                println "Failed (try ${ct}) to update property ${prop.key}: ${e.message}"
            } else {
                throw(e)
            }
        }
    }
}

SourceManager.getInstance().reloadSource("eduLDAP")

println "Testing subject sources after import:"
SourceManager.instance.sources.each {
    println "${it.id}: ${it.name}"
}

GrouperLoader.scheduleJobs()

[
    'CHANGE_LOG_consumer_provisioner_incremental_eduPersonAffiliation',
    'CHANGE_LOG_consumer_provisioner_incremental_eduPersonEntitlement',
    'CHANGE_LOG_consumer_provisioner_incremental_groupOfNames',
    'OTHER_JOB_provisioner_full_eduPersonAffiliation',
    'OTHER_JOB_provisioner_full_eduPersonEntitlement',
    'OTHER_JOB_provisioner_full_groupOfNames',
].each {
    GrouperLoader.schedulerFactory().getScheduler().pauseJob(new JobKey(it))
}

/***** Employee by Dept Loader *****/

def group = new GroupSave(gs).assignName("etc:loader:hr:employeeDeptLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:HR:employeeDeptLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "hr")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:hr:employee:dept:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''SELECT person_id AS subject_id,
       'eduLDAP' AS subject_source_id,
       concat('basis:hr:employee:dept:',D.dept_id,':',role) AS group_name
 FROM hr_jobs J
  JOIN hr_positions P ON J.position_id = P.position_id
  JOIN hr_depts D ON P.dept_id = D.dept_id''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''SELECT DISTINCT concat('basis:hr:employee:dept:',D.dept_id,':',role) AS group_name,
       concat('basis:Human Resources:Employee:Department:',D.name,' (',D.dept_id,'):',D.name, ' ', role) AS group_display_name
 FROM hr_jobs J
  JOIN hr_positions P ON J.position_id = P.position_id
  JOIN hr_depts D ON P.dept_id = D.dept_id''')

//group.setAttribute(GrouperLoader.GROUPER_LOADER_PRIORITY, priority)

GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:hr:employeeDeptLoader")



Stem stem = StemFinder.findByName(gs, "basis:hr:employee:dept", true)
assignObjectTypeForStem(stem, "basis", "HRIS", "Employees grouped by department and role")


// Course Loader

def group = new GroupSave(gs).assignName("etc:loader:sis:courseLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Student Information Systems:courseLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "sis")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:sis:course:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''SELECT E.person_id AS subject_id, 'eduLDAP' AS subject_source_id, concat('basis:sis:course:', lower(C.dept_id), ':', lower(C.dept_id), C.course_num, ':', role) AS group_name
 FROM sis_enrollment E
 JOIN sis_courses C ON E.course_id = C.course_id
 JOIN sis_acad_depts D ON C.dept_id = D.dept_id''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''SELECT DISTINCT concat('basis:sis:course:',lower(C.dept_id), ':', lower(C.dept_id), C.course_num, ':', role) AS group_name,
 concat('basis:Student Information Systems:Courses:', D.name,' (', D.dept_id, '):', C.dept_id, C.course_num, ' ', replace(C.title, ':', ' -'), ':', C.dept_id, C.course_num, ' ', UPPER(substring(role,1,1)), lower(substring(role,2))) AS group_display_name
 FROM sis_enrollment E
 JOIN sis_courses C ON E.course_id = C.course_id
 JOIN sis_acad_depts D ON C.dept_id = D.dept_id''')


GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:sis:courseLoader")

Stem stem = StemFinder.findByName(gs, "basis:sis:course", true)
assignObjectTypeForStem(stem, "basis", "SIS", "Students and instructor groups for each course")


// Student Career Loader

def group = new GroupSave(gs).assignName("etc:loader:sis:studentCareerLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Student Information Systems:studentCareerLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "sis")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:sis:career:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''select distinct person_id as subject_id, 'eduLDAP' as subject_source_id, concat('basis:sis:career:', lower(acad_career_id), ':', coalesce(grad_year_expected, 'no_year')) as group_name
 from sis_stu_programs''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''select distinct concat('basis:sis:career:', lower(P.acad_career_id), ':', coalesce(grad_year_expected, 'no_year')) as group_name,
 concat('basis:Student Information Systems:Careers:', C.description, ' (', P.acad_career_id, '):', P.acad_career_id, ' ', coalesce(grad_year_expected, 'No Year')) as group_display_name
 from sis_stu_programs P join sis_acad_careers C on P.acad_career_id = C.acad_career_id''')


GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:sis:studentCareerLoader")

Stem stem = StemFinder.findByName(gs, "basis:sis:career", true)
assignObjectTypeForStem(stem, "basis", "SIS", "Students grouped by academic program and expected graduation year")


// Student Career By Year Loader

def group = new GroupSave(gs).assignName("etc:loader:sis:studentCareerByGradYearLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Student Information Systems:studentCareerByGradYearLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "sis")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:sis:exp_grad_year:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''select distinct person_id as subject_id, 'eduLDAP' as subject_source_id, concat('basis:sis:exp_grad_year:', coalesce(grad_year_expected, 'no_year')) as group_name
 from sis_stu_programs''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''select distinct concat('basis:sis:exp_grad_year:', coalesce(grad_year_expected, 'no_year')) as group_name,
 concat('basis:Student Information Systems:Expected Grad Year:', case when grad_year_expected is null then 'No Grad Year' else concat('Class of ',  grad_year_expected) end ) as group_display_name
 from sis_stu_programs P join sis_acad_careers C on P.acad_career_id = C.acad_career_id''')


GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:sis:studentCareerByGradYearLoader")

Stem stem = StemFinder.findByName(gs, "basis:sis:exp_grad_year", true)
assignObjectTypeForStem(stem, "basis", "SIS", "Students grouped by expected graduation year")


// SIS Overall Program Status Loader

def group = new GroupSave(gs).assignName("etc:loader:sis:overallProgStatusLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Student Information Systems:overallProgStatusLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "sis")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:sis:prog_status:all:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''select P.person_id AS subject_id, 'eduLDAP' AS subject_source_id,
 concat('basis:sis:prog_status:all:', lower(P.prog_status_id)) AS group_name
 from sis_stu_programs P''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''SELECT concat('basis:sis:prog_status:all:',lower(PS.prog_status_id)) AS group_name,
 concat('basis:Student Information Systems:Program Status:All by Program Status:', PS.description) AS group_display_name
 FROM sis_prog_status PS''')


GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:sis:overallProgStatusLoader")

Stem stem = StemFinder.findByName(gs, "basis:sis:prog_status:all", true)
assignObjectTypeForStem(stem, "basis", "SIS", "Students grouped by program status, regardless of year")


// SIS Program Status By Year Loader

def group = new GroupSave(gs).assignName("etc:loader:sis:yearAndProgStatusLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Student Information Systems:yearAndProgStatusLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "sis")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "basis:sis:prog_status:year:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''select P.person_id AS subject_id, 'eduLDAP' AS subject_source_id,
 concat('basis:sis:prog_status:year:', lower(P.prog_status_id), ':', coalesce(grad_year_expected, 'no_year')) AS group_name
 from sis_stu_programs P''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''select distinct
 concat('basis:sis:prog_status:year:', lower(P.prog_status_id), ':', coalesce(grad_year_expected, 'no_year')) AS group_name,
 concat('basis:Student Information Systems:Program Status:by Program Status and Year:', PS.description, ' (', PS.prog_status_id, '):', PS.description, ' ', coalesce(grad_year_expected, 'No Year')) AS group_display_name
 from sis_stu_programs P join sis_prog_status PS on P.prog_status_id = PS.prog_status_id''')


GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:sis:yearAndProgStatusLoader")

Stem stem = StemFinder.findByName(gs, "basis:sis:prog_status:year", true)
assignObjectTypeForStem(stem, "basis", "SIS", "Students grouped by program status and expected grad year")


// Ref All Employee By Role Loader

def group = new GroupSave(gs).assignName("etc:loader:ref:refEmployeeRoleLoader").assignCreateParentStemsIfNotExist(true).assignDisplayName("etc:loader:Reference:refEmployeeRoleLoader").save()

GroupType loaderType = GroupTypeFinder.find("grouperLoader", false)
group.addType(loaderType, false)

group.setAttribute(GrouperLoader.GROUPER_LOADER_DB_NAME, "grouper")
group.setAttribute(GrouperLoader.GROUPER_LOADER_TYPE, "SQL_GROUP_LIST")
group.setAttribute(GrouperLoader.GROUPER_LOADER_SCHEDULE_TYPE, "CRON")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUARTZ_CRON, "0 0 6 * * ?")
//group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUPS_LIKE, "ref:role:emp:%")
group.setAttribute(GrouperLoader.GROUPER_LOADER_QUERY, '''SELECT name AS subject_identifier,
       'g:gsa' AS subject_source_id,
       concat('ref:role:emp:',extension) AS group_name
  FROM grouper_groups
 WHERE name LIKE 'basis:hr:employee:dept:%' ''')
group.setAttribute(GrouperLoader.GROUPER_LOADER_GROUP_QUERY, '''SELECT DISTINCT concat('ref:role:emp:',extension) AS group_name,
 concat('ref:role:Employee by Role:','All ',UPPER(substring(extension,1,1)),lower(substring(extension,2))) AS group_display_name
FROM grouper_groups
WHERE name LIKE 'basis:hr:employee:dept:%' ''')

GrouperLoaderType.validateAndScheduleSqlLoad(group, null, false)
runJobUntilSucceeds(gs, group, "etc:loader:ref:refEmployeeRoleLoader")

Stem stem = StemFinder.findByName(gs, "ref:role:emp", true)
assignObjectTypeForStem(stem, "ref", "HR, IAM", "All employees by role")


/***** Run the types daemon to make sure the tags are up to date *****/

println "Running OTHER_JOB_grouperObjectTypeDaemon"
OtherJobBase.OtherJobInput otherJobInput = new OtherJobBase.OtherJobInput()
//Which one of these to run? otherJobInput.setJobName("OTHER_JOB_grouperObjectTypeDaemon")
otherJobInput.setJobName("OTHER_JOB_objectTypesFullSyncDaemon")
otherJobInput.setHib3GrouperLoaderLog(new Hib3GrouperLoaderLog())
otherJobInput.setGrouperSession(gs)
//new GrouperObjectTypesDaemonLogic().run(otherJobInput)


// Ad-hoc group for Transfer Students (just create the ad-hoc folder for now, they will create the group in the UI)

def adhocStem = new StemSave(gs).assignName("basis:adhoc").
        assignCreateParentStemsIfNotExist(true).
        assignDescription("Basis groups not loader jobs; could be a batch job using a web service call, an import from the UI, etc.").
        assignDisplayName("basis:Ad Hoc").
        save()


/***** Provisioners *****/

GrouperLoader.scheduleJobs()

/* TODO


Improvement: subject diagnostics should have placeholder text, not actual text that needs to be cleared
bug: grouper.requireGroup.name.0 defined twice. Also refers to a group that isn't set up in the base
bug: stop logging grouperUiUserData for audit
    Recent activity	Activity Date
    Edited group grouperUiUserData .	2021/07/14 5:31 AM
    Added group grouperUiUserData .	2021/07/14 5:31 AM
    Added folder grouperUi .	2021/07/14 5:31 AM

*/

/***** Add IAM staff to the wheel group *****/

Group iamStaff = GroupFinder.findByName(gs, "basis:hr:employee:dept:10904:staff", true)
Group sysadminGroup = GroupFinder.findByName(gs, "etc:sysadmingroup", true)
sysadminGroup.addMember(iamStaff.toSubject(), false)

/***** Add groups to global_deny *****/

GroupFinder.findByName(gs, "ref:iam:global_deny", true).addMember(
        GroupFinder.findByName(gs, "ref:security:locked_by_ciso", true).toSubject())
GroupFinder.findByName(gs, "ref:iam:global_deny", true).addMember(
        GroupFinder.findByName(gs, "ref:iam:closure", true).toSubject())

/***** Add READ|UPDATE for ISO staff on the Global Deny group *****/

Group g = GroupFinder.findByName(gs, "ref:security:locked_by_ciso", true)
Group g2 = GroupFinder.findByName(gs, "basis:hr:employee:dept:10902:staff", true)

g.grantPriv(g2.toSubject(), Privilege.READ, false)
g.grantPriv(g2.toSubject(), Privilege.UPDATE, false)


/***** Create an All faculty/Staff group to be used as a member filter *****/

def group = new GroupSave(gs).assignName("ref:role:all_facstaff").assignDisplayExtension("All Faculty/Staff").save()
["ref:role:emp:staff", "ref:role:emp:faculty"].each {
    Subject s = SubjectFinder.findByIdentifierAndSource(it, "g:gsa", true)
    group.addMember(s, false)
}

assignObjectTypeForGroup(group, "ref", "HR, IAM", "Combines the All Faculty plus All Staff reference groups")


/***** Empty the changelog temp now, to save on the first container startup ****/

//loaderRunOneJob("CHANGE_LOG_changeLogTempToChangeLog")

/***** Schedule jobs is an upgrade task for 2.5.55 ****/
//GrouperLoader.scheduleJobs()

/***** The instrumentation daemon hangs and fails since it can't reach the collector from AWS *****/
GrouperLoader.schedulerFactory().getScheduler().pauseJob(new JobKey("OTHER_JOB_tierInstrumentationDaemon"))


/***** Empty the changelog temp now, to save on the first container startup; also needed for PIT so sql cache can populate ****/
loaderRunOneJob("CHANGE_LOG_changeLogTempToChangeLog")

/***** In 5.20.0, can't start up until the membership cache is created. Need to do now otherwise we are locked out! *****/
loaderRunOneJob("CHANGE_LOG_consumer_compositeMemberships")
loaderRunOneJob("CHANGE_LOG_changeLogTempToChangeLog")
loaderRunOneJob("OTHER_JOB_sqlCacheFullSync")
loaderRunOneJob("OTHER_JOB_sqlCacheHistoryFullSync")

//edu.internet2.middleware.grouper.sqlCache.SqlCacheFullSyncDaemon.runNowWithoutDaemon(true)

/***** MCP access *****/
// etc:mcp:* groups are created automatically when grouper.is.mcp = true is set.
def mcpAccess = [
    "mcpUsersAdminReadWrite": ["etc:sysadmingroup"],
    "mcpUsersReadwrite": ["etc:sysadmingroup"],
    "mcpUsersCanRunSqlReadonly": ["etc:sysadmingroup"],
    "mcpUsersReadonly": ["basis:hr:employee:dept:10830:staff"], // HR
]

mcpAccess.each { extension, members ->
    try {
        Group mcpGroup = GroupFinder.findByName(gs, "etc:mcp:${extension}", false)
        if (mcpGroup != null) {
            members.each { memberName ->
                try {
                    Subject memberSubject = SubjectFinder.findByIdentifierAndSource(memberName, "g:gsa", true)
                    mcpGroup.addMember(memberSubject, false)
                    println "Added ${memberName} to etc:mcp:${extension}"
                } catch (Exception e) {
                    println "WARN: Could not add ${memberName} to etc:mcp:${extension}: " + e.message
                }
            }
        } else {
            println "WARN: etc:mcp:${extension} not found; configure grouper.is.mcp = true"
        }
    } catch (Exception e) {
        println "WARN: Error processing etc:mcp:${extension}: " + e.message
    }
}
