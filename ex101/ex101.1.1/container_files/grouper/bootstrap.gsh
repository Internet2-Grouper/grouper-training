/** START groovysh.profile imports for development, so don't need manual imports **/
//<editor-fold desc="groovysh.profile">
//:set verbosity QUIET
//:set interpreterMode false


import edu.internet2.middleware.grouper.*;
import edu.internet2.middleware.grouper.app.gsh.*;
import edu.internet2.middleware.grouper.privs.*;
import edu.internet2.middleware.grouper.misc.*;
import edu.internet2.middleware.grouper.app.misc.*
import edu.internet2.middleware.grouper.util.*
import edu.internet2.middleware.subject.*
//</editor-fold>
/** END groovysh.profile imports **/

import edu.internet2.middleware.grouper.app.grouperTypes.*
import edu.internet2.middleware.grouper.app.loader.db.Hib3GrouperLoaderLog
import edu.internet2.middleware.grouper.cfg.dbConfig.GrouperDbConfig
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


// Set grouper.properties

GrouperDbConfig config = new GrouperDbConfig().configFileName("grouper.properties")

config.propertyName("provisioner.eduPersonAffiliation.canFullSync").value('''true''').store()

// email settings
config.propertyName("grouper.ui.url").value('''https://localhost:8443/grouper/''').store()
config.propertyName("mail.smtp.server").value('''localhost''').store()
config.propertyName("mail.smtp.port").value('''1025''').store()
config.propertyName("mail.smtp.ssl").value('''false''').store()
config.propertyName("mail.smtp.starttls.enable").value('''false''').store()
config.propertyName("mail.smtp.from.address").value('''grouper@internet2.edu.invalid''').store()
config.propertyName("mail.smtp.externalSystemTestToType").value('''emailAddress''').store()
config.propertyName("mail.smtp.externalSystemTestToAddress").value('''grouper@internet2.edu.invalid''').store()
config.propertyName("mail.smtp.externalSystemTestSubject").value('''Test of Grouper mail''').store()
config.propertyName("mail.smtp.externalSystemTestBody").value('''This is a test of grouper mail''').store()


// Autopopulate policy deny group
config.propertyName("grouper.lockoutGroup.name.0").value('''ref:iam:global_deny''').store()

// Used for policy "require users in other group"
config.propertyName("grouper.requireGroup.name.0").value('''ref:role:all_facstaff''').store()

// Used in membership filter
config.propertyName("grouper.membership.customComposite.uiKey.0").value('''customCompositeAllFacStaff''').store()
config.propertyName("grouper.membership.customComposite.compositeType.0").value('''intersection''').store()
config.propertyName("grouper.membership.customComposite.groupName.0").value('''ref:role:all_facstaff''').store()

config.propertyName("grouper.membership.customComposite.uiKey.1").value('''customCompositeMinusFacStaff''').store()
config.propertyName("grouper.membership.customComposite.compositeType.1").value('''complement''').store()
config.propertyName("grouper.membership.customComposite.groupName.1").value('''ref:role:all_facstaff''').store()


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

GrouperSession.startRootSessionIfNotStarted()  // 2.6.15.1 not sure why the session keeps going away

GrouperDbConfig config = new GrouperDbConfig().configFileName("grouper-loader.properties")

GrouperDbConfig textConfig = new GrouperDbConfig().configFileName("grouper.text.en.us.properties")
/* eduPersonAffiliation provisioner -- exercise 201.3 */

config.propertyName("provisioner.eduPersonAffiliation.class").value('''edu.internet2.middleware.grouper.app.ldapProvisioning.LdapSync''').store()
config.propertyName("provisioner.eduPersonAffiliation.customizeGroupCrud").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.deleteGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityAttributeValueCache0entityAttribute").value('''ldap_dn''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityAttributeValueCache0source").value('''target''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityAttributeValueCache0type").value('''entityAttribute''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityMatchingAttribute0name").value('''uid''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityMatchingAttributeCount").value('''1''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityMembershipAttributeName").value('''eduPersonAffiliation''').store()
config.propertyName("provisioner.eduPersonAffiliation.entityMembershipAttributeValue").value('''groupAttributeValueCache0''').store()
config.propertyName("provisioner.eduPersonAffiliation.groupAttributeValueCache0groupAttribute").value('''affiliation''').store()
config.propertyName("provisioner.eduPersonAffiliation.groupAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.groupAttributeValueCache0source").value('''grouper''').store()
config.propertyName("provisioner.eduPersonAffiliation.groupAttributeValueCache0type").value('''groupAttribute''').store()
config.propertyName("provisioner.eduPersonAffiliation.groupAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.hasTargetEntityLink").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.insertGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonAffiliation.ldapExternalSystemConfigId").value('''demo''').store()
config.propertyName("provisioner.eduPersonAffiliation.numberOfEntityAttributes").value('''4''').store()
config.propertyName("provisioner.eduPersonAffiliation.numberOfGroupAttributes").value('''1''').store()
config.propertyName("provisioner.eduPersonAffiliation.operateOnGrouperEntities").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.operateOnGrouperGroups").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.operateOnGrouperMemberships").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.provisioningType").value('''entityAttributes''').store()
config.propertyName("provisioner.eduPersonAffiliation.selectAllEntities").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.selectGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonAffiliation.startWith").value('''this is start with read only''').store()
config.propertyName("provisioner.eduPersonAffiliation.subjectSourcesToProvision").value('''eduLDAP''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.0.name").value('''ldap_dn''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.1.multiValued").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.1.name").value('''eduPersonAffiliation''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.1.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.1.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.2.name").value('''uid''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.2.translateExpressionType").value('''grouperProvisioningEntityField''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.2.translateFromGrouperProvisioningEntityField").value('''subjectIdentifier0''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.multiValued").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.name").value('''objectClass''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.translateExpressionType").value('''staticValues''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetEntityAttribute.3.translateFromStaticValues").value('''eduPerson''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetGroupAttribute.0.name").value('''affiliation''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetGroupAttribute.0.translateExpressionType").value('''grouperProvisioningGroupField''').store()
config.propertyName("provisioner.eduPersonAffiliation.targetGroupAttribute.0.translateFromGrouperProvisioningGroupField").value('''extension''').store()
config.propertyName("provisioner.eduPersonAffiliation.updateGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonAffiliation.userSearchBaseDn").value('''ou=people,dc=internet2,dc=edu''').store()

config.propertyName("changeLog.consumer.provisioner_incremental_eduPersonAffiliation.class").value('''edu.internet2.middleware.grouper.changeLog.esb.consumer.EsbConsumer''').store()
config.propertyName("changeLog.consumer.provisioner_incremental_eduPersonAffiliation.provisionerConfigId").value('''eduPersonAffiliation''').store()
config.propertyName("changeLog.consumer.provisioner_incremental_eduPersonAffiliation.publisher.class").value('''edu.internet2.middleware.grouper.app.provisioning.ProvisioningConsumer''').store()
config.propertyName("changeLog.consumer.provisioner_incremental_eduPersonAffiliation.publisher.debug").value('''false''').store()
config.propertyName("changeLog.consumer.provisioner_incremental_eduPersonAffiliation.quartzCron").value('''0 * * * * ?''').store()
config.propertyName("otherJob.provisioner_full_eduPersonAffiliation.class").value('''edu.internet2.middleware.grouper.app.provisioning.GrouperProvisioningFullSyncJob''').store()
config.propertyName("otherJob.provisioner_full_eduPersonAffiliation.provisionerConfigId").value('''eduPersonAffiliation''').store()
config.propertyName("otherJob.provisioner_full_eduPersonAffiliation.quartzCron").value('''0 8 4 * * ?''').store()

// We want to leave the incremental paused at first to avoid confusion.
// looks like this needs to be called after scheduleJobs() in order to be effective
//GrouperLoader.schedulerFactory().getScheduler().pauseJob(new JobKey("CHANGE_LOG_consumer_provisioner_incremental_eduPersonAffiliation"))

/* eduPersonEntitlement provisioner -- exercise 201.4 */

GrouperSession.startRootSessionIfNotStarted()  // 2.6.15.1 not sure why the session keeps going away

config.propertyName("provisioner.eduPersonEntitlement.class").value('''edu.internet2.middleware.grouper.app.ldapProvisioning.LdapSync''').store()
config.propertyName("provisioner.eduPersonEntitlement.configureMetadata").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.customizeGroupCrud").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.deleteGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityAttributeValueCache0entityAttribute").value('''ldap_dn''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityAttributeValueCache0source").value('''target''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityAttributeValueCache0type").value('''entityAttribute''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityMatchingAttribute0name").value('''uid''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityMatchingAttributeCount").value('''1''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityMembershipAttributeName").value('''eduPersonEntitlement''').store()
config.propertyName("provisioner.eduPersonEntitlement.entityMembershipAttributeValue").value('''groupAttributeValueCache0''').store()
config.propertyName("provisioner.eduPersonEntitlement.groupAttributeValueCache0groupAttribute").value('''entitlement_string''').store()
config.propertyName("provisioner.eduPersonEntitlement.groupAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.groupAttributeValueCache0source").value('''grouper''').store()
config.propertyName("provisioner.eduPersonEntitlement.groupAttributeValueCache0type").value('''groupAttribute''').store()
config.propertyName("provisioner.eduPersonEntitlement.groupAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.hasTargetEntityLink").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.insertGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonEntitlement.ldapExternalSystemConfigId").value('''demo''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.formElementType").value('''text''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.name").value('''md_entitlementValue''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.showForGroup").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.valueType").value('''string''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.canChange").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.metadata.0.canUpdate").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.numberOfEntityAttributes").value('''4''').store()
config.propertyName("provisioner.eduPersonEntitlement.numberOfGroupAttributes").value('''1''').store()
config.propertyName("provisioner.eduPersonEntitlement.numberOfMetadata").value('''1''').store()
config.propertyName("provisioner.eduPersonEntitlement.operateOnGrouperEntities").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.operateOnGrouperGroups").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.operateOnGrouperMemberships").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.provisioningType").value('''entityAttributes''').store()
config.propertyName("provisioner.eduPersonEntitlement.selectAllEntities").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.selectGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonEntitlement.startWith").value('''this is start with read only''').store()
config.propertyName("provisioner.eduPersonEntitlement.subjectSourcesToProvision").value('''eduLDAP''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.0.name").value('''ldap_dn''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.1.name").value('''eduPersonEntitlement''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.2.name").value('''uid''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.2.translateExpressionType").value('''grouperProvisioningEntityField''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.2.translateFromGrouperProvisioningEntityField").value('''subjectIdentifier0''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.multiValued").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.name").value('''objectClass''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.translateExpressionType").value('''staticValues''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetEntityAttribute.3.translateFromStaticValues").value('''eduPerson''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetGroupAttribute.0.name").value('''entitlement_string''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetGroupAttribute.0.translateExpression").value('''${grouperUtil.defaultIfBlank(grouperProvisioningGroup.retrieveAttributeValueString('md_entitlementValue') , grouperProvisioningGroup.name )}''').store()
config.propertyName("provisioner.eduPersonEntitlement.targetGroupAttribute.0.translateExpressionType").value('''translationScript''').store()
config.propertyName("provisioner.eduPersonEntitlement.updateGroups").value('''false''').store()
config.propertyName("provisioner.eduPersonEntitlement.userSearchBaseDn").value('''ou=people,dc=internet2,dc=edu''').store()

textConfig.propertyName("md_entitlementValue_eduPersonEntitlement_label").value('''Entitlement String''').store()
textConfig.propertyName("md_entitlementValue_eduPersonEntitlement_description").value(
        '''Static string value to use as the entitlement. Will use the group name if not set''').store()

/* for this exercise, they will create a full sync provisioner in the UI */


/* groupOfNames provisioner -- exercise 40x */

GrouperSession.startRootSessionIfNotStarted()  // 2.6.15.1 not sure why the session keeps going away

config.propertyName("provisioner.groupOfNames.class").value('''edu.internet2.middleware.grouper.app.ldapProvisioning.LdapSync''').store()
config.propertyName("provisioner.groupOfNames.entityAttributeValueCache0entityAttribute").value('''ldap_dn''').store()
config.propertyName("provisioner.groupOfNames.entityAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.groupOfNames.entityAttributeValueCache0source").value('''target''').store()
config.propertyName("provisioner.groupOfNames.entityAttributeValueCache0type").value('''entityAttribute''').store()
config.propertyName("provisioner.groupOfNames.entityAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.groupOfNames.entityMatchingAttribute0name").value('''uid''').store()
config.propertyName("provisioner.groupOfNames.entityMatchingAttributeCount").value('''1''').store()
config.propertyName("provisioner.groupOfNames.groupAttributeValueCache0groupAttribute").value('''ldap_dn''').store()
config.propertyName("provisioner.groupOfNames.groupAttributeValueCache0has").value('''true''').store()
config.propertyName("provisioner.groupOfNames.groupAttributeValueCache0source").value('''target''').store()
config.propertyName("provisioner.groupOfNames.groupAttributeValueCache0type").value('''groupAttribute''').store()
config.propertyName("provisioner.groupOfNames.groupAttributeValueCacheHas").value('''true''').store()
config.propertyName("provisioner.groupOfNames.groupDnType").value('''flat''').store()
config.propertyName("provisioner.groupOfNames.groupMatchingAttribute0name").value('''cn''').store()
config.propertyName("provisioner.groupOfNames.groupMatchingAttributeCount").value('''1''').store()
config.propertyName("provisioner.groupOfNames.groupMembershipAttributeName").value('''member''').store()
config.propertyName("provisioner.groupOfNames.groupMembershipAttributeValue").value('''entityAttributeValueCache0''').store()
config.propertyName("provisioner.groupOfNames.groupRdnAttribute").value('''cn''').store()
config.propertyName("provisioner.groupOfNames.groupSearchBaseDn").value('''ou=groups,dc=internet2,dc=edu''').store()
config.propertyName("provisioner.groupOfNames.hasTargetEntityLink").value('''true''').store()
config.propertyName("provisioner.groupOfNames.hasTargetGroupLink").value('''true''').store()
config.propertyName("provisioner.groupOfNames.ldapExternalSystemConfigId").value('''demo''').store()
config.propertyName("provisioner.groupOfNames.numberOfEntityAttributes").value('''3''').store()
config.propertyName("provisioner.groupOfNames.numberOfGroupAttributes").value('''5''').store()
config.propertyName("provisioner.groupOfNames.operateOnGrouperEntities").value('''true''').store()
config.propertyName("provisioner.groupOfNames.operateOnGrouperGroups").value('''true''').store()
config.propertyName("provisioner.groupOfNames.operateOnGrouperMemberships").value('''true''').store()
config.propertyName("provisioner.groupOfNames.provisioningType").value('''groupAttributes''').store()
config.propertyName("provisioner.groupOfNames.selectAllEntities").value('''false''').store()
config.propertyName("provisioner.groupOfNames.startWith").value('''this is start with read only''').store()
config.propertyName("provisioner.groupOfNames.subjectSourcesToProvision").value('''eduLDAP''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.0.name").value('''ldap_dn''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.1.name").value('''uid''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.1.translateExpressionType").value('''grouperProvisioningEntityField''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.1.translateFromGrouperProvisioningEntityField").value('''subjectIdentifier0''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.multiValued").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.name").value('''objectClass''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.translateExpressionType").value('''staticValues''').store()
config.propertyName("provisioner.groupOfNames.targetEntityAttribute.2.translateFromStaticValues").value('''eduPerson''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.0.name").value('''ldap_dn''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.1.name").value('''cn''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.1.translateExpressionType").value('''grouperProvisioningGroupField''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.1.translateFromGrouperProvisioningGroupField").value('''name''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.2.defaultValue").value('''<emptyString>''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.2.multiValued").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.2.name").value('''member''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.2.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.2.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.multiValued").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.name").value('''objectClass''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.showAdvancedAttribute").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.showAttributeValueSettings").value('''true''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.translateExpressionType").value('''staticValues''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.3.translateFromStaticValues").value('''top,groupOfNames''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.4.name").value('''description''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.4.translateExpressionType").value('''grouperProvisioningGroupField''').store()
config.propertyName("provisioner.groupOfNames.targetGroupAttribute.4.translateFromGrouperProvisioningGroupField").value('''description''').store()
config.propertyName("provisioner.groupOfNames.userSearchBaseDn").value('''ou=people,dc=internet2,dc=edu''').store()

config.propertyName("otherJob.groupOfNames_full_sync.class").value('''edu.internet2.middleware.grouper.app.provisioning.GrouperProvisioningFullSyncJob''').store()
config.propertyName("otherJob.groupOfNames_full_sync.provisionerConfigId").value('''groupOfNames''').store()
config.propertyName("otherJob.groupOfNames_full_sync.quartzCron").value('''0 0 4 * * ?''').store()
//GrouperLoader.scheduleJobs()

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

GrouperLoader.scheduleJobs()

// looks like this needs to be called after scheduleJobs() in order to be effective
GrouperLoader.schedulerFactory().getScheduler().pauseJob(new JobKey("CHANGE_LOG_consumer_provisioner_incremental_eduPersonAffiliation"))


/***** Data fields *****/

config = new GrouperDbConfig().configFileName("grouper.properties")

config.propertyName("grouperPrivacyRealm.hr_employees.privacyRealmName").value('''hr_employees''').store()
config.propertyName("grouperPrivacyRealm.hr_employees.privacyRealmPublic").value('''true''').store()
config.propertyName("grouperPrivacyRealm.sis_courses.privacyRealmName").value('''sis_courses''').store()
config.propertyName("grouperPrivacyRealm.sis_courses.privacyRealmPublic").value('''true''').store()
config.propertyName("grouperPrivacyRealm.sis_programs.privacyRealmName").value('''sis_programs''').store()
config.propertyName("grouperPrivacyRealm.sis_programs.privacyRealmPublic").value('''true''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.descriptionHtml").value('''HR Department Code''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldAliases").value('''dept_code''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_dept_abbrev.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_dept_id.descriptionHtml").value('''HR 5-digit Department ID''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldAliases").value('''dept_id''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_dept_id.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_dept_name.descriptionHtml").value('''HR Department Name''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldAliases").value('''dept_name''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_dept_name.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_org_abbrev.descriptionHtml").value('''Umbrella Org Short Code''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldAliases").value('''org_code''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_org_abbrev.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_org_name.descriptionHtml").value('''Umbrella Org Name''').store()
config.propertyName("grouperDataField.hr_org_name.fieldAliases").value('''org_name''').store()
config.propertyName("grouperDataField.hr_org_name.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_org_name.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_org_name.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_org_name.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_org_name.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_org_name.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_org_name.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.descriptionHtml").value('''HR Parent Dept Code''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldAliases").value('''parent_dept_code''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_parent_dept_abbrev.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.descriptionHtml").value('''HR 5-digit Parent Dept Id''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldAliases").value('''parent_dept_id''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_parent_dept_id.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_position_id.descriptionHtml").value('''The Position ID''').store()
config.propertyName("grouperDataField.hr_position_id.fieldAliases").value('''position_id''').store()
config.propertyName("grouperDataField.hr_position_id.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_position_id.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_position_id.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_position_id.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_position_id.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_position_id.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_position_id.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataField.hr_role.descriptionHtml").value('''HR Role (staff, faculty, etc))''').store()
config.propertyName("grouperDataField.hr_role.fieldAliases").value('''role''').store()
config.propertyName("grouperDataField.hr_role.fieldDataAssignableTo").value('''individuals''').store()
config.propertyName("grouperDataField.hr_role.fieldDataStorePit").value('''false''').store()
config.propertyName("grouperDataField.hr_role.fieldDataStructure").value('''rowColumn''').store()
config.propertyName("grouperDataField.hr_role.fieldDataType").value('''string''').store()
config.propertyName("grouperDataField.hr_role.fieldDataUse").value('''informational''').store()
config.propertyName("grouperDataField.hr_role.fieldMultiValued").value('''true''').store()
config.propertyName("grouperDataField.hr_role.fieldPrivacyRealm").value('''hr_employees''').store()
config.propertyName("grouperDataProvider.hr_data.name").value('''hr_data''').store()
config.propertyName("grouperDataProvider.sis_data.name").value('''sis_data''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerConfigId").value('''hr_data''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.0.providerDataFieldAttribute").value('''position_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.0.providerDataFieldConfigId").value('''hr_position_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.0.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.1.providerDataFieldAttribute").value('''role''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.1.providerDataFieldConfigId").value('''hr_role''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.1.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.2.providerDataFieldAttribute").value('''dept_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.2.providerDataFieldConfigId").value('''hr_dept_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.2.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.3.providerDataFieldAttribute").value('''dept_name''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.3.providerDataFieldConfigId").value('''hr_dept_name''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.3.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.4.providerDataFieldAttribute").value('''parent_dept_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.4.providerDataFieldConfigId").value('''hr_parent_dept_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.4.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.5.providerDataFieldAttribute").value('''parent_dept_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.5.providerDataFieldConfigId").value('''hr_parent_dept_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.5.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.6.providerDataFieldAttribute").value('''org_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.6.providerDataFieldConfigId").value('''hr_org_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.6.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.7.providerDataFieldAttribute").value('''org_name''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.7.providerDataFieldConfigId").value('''hr_org_name''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.7.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.8.providerDataFieldAttribute").value('''dept_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.8.providerDataFieldConfigId").value('''hr_dept_abbrev''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataField.8.providerDataFieldMappingType").value('''attribute''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryDataStructure").value('''row''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryNumberOfDataFields").value('''9''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryRowConfigId").value('''hr_positions''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQuerySqlConfigId").value('''hr''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQuerySqlQuery").value('''select     J.person_id,     P.position_id, P.role,     D.dept_id, D.abbrev as dept_abbrev, D.name as dept_name,     PD.dept_id as parent_dept_id, PD.abbrev as parent_dept_abbrev,     Org.abbrev as org_abbrev, OrgDept.name as org_name from hr_jobs J join hr_positions P on J.position_id = P.position_id join hr_depts D on P.dept_id = D.dept_id left join hr_depts PD on D.parent_dept_id = PD.dept_id left join hr_orgs Org on D.dept_id between Org.min_dept_id and Org.max_dept_id left join hr_depts OrgDept on Org.dept_id = OrgDept.dept_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQuerySubjectIdAttribute").value('''person_id''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQuerySubjectIdType").value('''subjectId''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQuerySubjectSourceId").value('''eduLDAP''').store()
config.propertyName("grouperDataProviderQuery.hr_person_positions.providerQueryType").value('''sql''').store()
config.propertyName("grouperDataRow.hr_positions.descriptionHtml").value('''HR job assignments''').store()
config.propertyName("grouperDataRow.hr_positions.rowAliases").value('''hr_positions''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.0.colDataFieldConfigId").value('''hr_position_id''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.0.rowKeyField").value('''true''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.1.colDataFieldConfigId").value('''hr_role''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.2.colDataFieldConfigId").value('''hr_dept_id''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.3.colDataFieldConfigId").value('''hr_dept_name''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.4.colDataFieldConfigId").value('''hr_parent_dept_id''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.5.colDataFieldConfigId").value('''hr_parent_dept_abbrev''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.6.colDataFieldConfigId").value('''hr_dept_abbrev''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.7.colDataFieldConfigId").value('''hr_org_abbrev''').store()
config.propertyName("grouperDataRow.hr_positions.rowDataField.8.colDataFieldConfigId").value('''hr_org_name''').store()
config.propertyName("grouperDataRow.hr_positions.rowNumberOfDataFields").value('''9''').store()
config.propertyName("grouperDataRow.hr_positions.rowPrivacyRealm").value('''hr_employees''').store()


config = new GrouperDbConfig().configFileName("grouper-loader.properties")

// full sync job
config.propertyName("otherJob.dataProviderHR.class").value('''edu.internet2.middleware.grouper.dataField.GrouperDataProviderFullSyncJob''').store()
config.propertyName("otherJob.dataProviderHR.dataProviderConfigId").value('''hr_data''').store()
config.propertyName("otherJob.dataProviderHR.quartzCron").value('''0 0 5 * * ?''').store()

// incremental sync job
config.propertyName("otherJob.dataProviderHR_incremental.class").value('''edu.internet2.middleware.grouper.dataField.GrouperDataProviderIncrementalSyncJob''').store()
config.propertyName("otherJob.dataProviderHR_incremental.dataProviderConfigId").value('''hr_data''').store()
