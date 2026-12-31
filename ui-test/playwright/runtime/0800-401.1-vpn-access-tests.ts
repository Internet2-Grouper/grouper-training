import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0800.json');

test.describe.serial('vpnLegacyGroups', () => {
  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage({ ignoreHTTPSErrors: true, storageState: undefined });

    await page.goto('https://localhost:8443/Shibboleth.sso/Logout?return=https://localhost:8443/idp/profile/Logout');
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('textbox', { name: 'Username' }).fill('banderson');
    await page.getByRole('textbox', { name: 'Password' }).fill('password');
    await page.getByRole('button', { name: 'Login' }).click();
    await expect(page.locator('#theTopContainer')).toContainText('Logged in as Bob Anderson');
    await page.context().storageState({ path: authFile });
    await page.close();
  });

  test.use({ storageState: authFile });

  test('401.1-VPN access control - import ldap group', async ({ page }) => {

    /* Create legacy group and import */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Create new folder' }).click();
    await page.getByRole('textbox', { name: 'Folder name' }).fill('vpn');
    await page.getByRole('button', { name: 'Save' }).click();
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('vpn_legacy');
    await page.getByRole('button', { name: 'Save' }).click();

    /* Create loader */
    await expect(page.getByRole('button', { name: 'Show more actions for this' })).toBeVisible();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Loader' }).click();
    await page.getByText('Loader actions').click();
    await page.getByRole('link', { name: 'Edit loader configuration' }).click();
    await expect(page.getByLabel('Loader')).toBeVisible();
    await page.getByLabel('Loader').selectOption('true');
    await page.getByLabel('Source type').selectOption('LDAP');
    await page.getByLabel('Loader type').selectOption('LDAP_SIMPLE');
    await page.getByLabel('Server ID').selectOption('demo');
    await page.getByRole('textbox', { name: 'LDAP filter' }).fill('(cn=vpn_users)');
    await page.getByRole('textbox', { name: 'Subject attribute name' }).fill('member');
    await page.getByRole('textbox', { name: 'Search base DN' }).fill('ou=groups,dc=internet2,dc=edu');
    await page.getByRole('textbox', { name: 'Schedule' }).fill('0 15 10 * * ? 2099');
    await page.getByLabel('Subject source ID').selectOption('eduLDAP');
    await page.getByLabel('Subject lookup type').selectOption('subjectIdentifier');
    await page.getByRole('textbox', { name: 'Subject expression' }).fill('${loaderLdapElUtils.convertDnToSpecificValue(subjectId)}');
    await page.getByRole('button', { name: 'Save' }).click();

    /* Loader diagnostics */
    await expect(page.getByRole('button', { name: 'Run loader diagnostics' })).toBeVisible();
    await page.getByRole('button', { name: 'Run loader diagnostics' }).click();
    await expect(page.locator('pre')).toContainText('SUCCESS: Found subject \'bcarrill\' in source: \'eduLDAP\' by identifier: Subject id: 800000003, sourceId: eduLDAP');

    /* schedule and run job */
    await page.getByText('Loader actions').click();
    await page.getByText('Run loader process to sync').click();
    await expect(page.getByText('Error scheduling group to run')).toBeVisible();

    await page.getByText('Loader actions').click();
    await page.getByText('Schedule loader process').click();
    await expect(page.getByText('Success: the loader process')).toBeVisible();

    await page.getByText('Loader actions').click();
    await page.getByText('Run loader process to sync').click();
    await page.getByText('Loader actions').click();

    /* Sleep then check status */
    await page.waitForTimeout(5000);
    await page.getByText('View loader logs').click();
    await expect(page.getByRole('cell', { name: 'Success' })).toBeVisible();
    await expect(page.getByText('This group is managed by loader group vpn_legacy. It was last fully loaded on')).toBeVisible();
    await expect(page.locator('#grouperMainContentDivId')).toContainText('Summary is: total: 1088');
  });

  test('401.1-VPN access control - vpn legacy facstaff', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    /* create legacy facstaff  */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('vpn_facstaff');
    await page.getByRole('button', { name: 'Save' }).click();

    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Edit composite' }).click();
    await page.getByText('Yes').click();
    await page.getByRole('combobox', { name: 'First factor group' }).fill('ref:role:all_facstaff');
    await page.getByRole('option', { name: 'ref:role:All Faculty/Staff' }).click();
    await page.getByLabel('Operation').selectOption('intersection');
    await page.getByRole('combobox', { name: 'Second factor group' }).fill('test:vpn:vpn_legacy');
    await page.getByRole('option', { name: 'test:vpn:vpn_legacy', exact: true }).click();
    await page.getByRole('button', { name: 'Save' }).or(page.getByRole('link', { name: 'Save' })).click();

    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1015');
  });

  test('401.1-VPN access control - vpn legacy exceptions', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    /* create legacy exceptions  */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('vpn_legacy_exceptions');
    await page.getByRole('button', { name: 'Save' }).click();

    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Edit composite' }).click();
    await page.getByText('Yes').click();
    await page.getByRole('combobox', { name: 'First factor group' }).fill('test:vpn:vpn_legacy');
    await page.getByRole('option', { name: 'test:vpn:vpn_legacy', exact: true }).click();
    await page.getByLabel('Operation').selectOption('complement');
    await page.getByRole('combobox', { name: 'Second factor group' }).fill('ref:role:all_facstaff');
    await page.getByRole('option', { name: 'ref:role:All Faculty/Staff' }).click();
    await page.getByRole('button', { name: 'Save' }).or(page.getByRole('link', { name: 'Save' })).click();

    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 73');
  });

  test('401.1-VPN access control - vpn legacy advanced filter', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_legacy$/ }).click();
    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1088');
    await page.getByRole('button', { name: 'Advanced' }).click();
    await page.getByLabel('Group filter').selectOption('0');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1015');
    await page.getByLabel('Group filter').selectOption('1');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 73');
  });

  test('401.1-VPN access control - vpn legacy export', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_legacy$/ }).click();
    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1088');
    await page.getByRole('button', { name: 'Advanced' }).click();
    await page.getByLabel('Group filter').selectOption('0');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1015');
    await page.getByLabel('Group filter').selectOption('1');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 73');
  });

  test('401.1-VPN access control - vpn legacy report', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_legacy_exceptions$/ }).click();
    await page.getByRole('tab', { name: 'Privileges' }).click();
    await page.getByRole('button', { name: 'Add members' }).click();

    /* add networking READ */
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('Networking Staff');
    await expect(page.getByText('basis:Human Resources:Employee:Department:Networking (10906):Networking staff')).toBeVisible();
    await page.getByRole('option', { name: /Department:Networking \(10906\):Networking staff$/ }).click();
    await page.getByRole('checkbox', { name: 'READ', exact: true }).check();
    await page.getByRole('button', { name: 'Add', exact: true }).click();

    /* Export */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Export members' }).click();
    await page.getByRole('radio', { name: 'All member data' }).check();
    await page.getByText('Download now').click();
    await page.getByText('Return to group').click();

    /* Report */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Reports' }).click();
    await page.getByRole('button', { name: 'Show grouper report actions' }).click();
    await page.getByRole('link', { name: 'Add report' }).click();
    await page.getByLabel('Config type').selectOption('GSH');
    await page.getByLabel('Config format').selectOption('CSV');
    await page.getByRole('textbox', { name: 'Report name' }).click();
    await page.getByRole('textbox', { name: 'Report name' }).fill('vpnLegacyExceptions');
    await page.getByRole('textbox', { name: 'File name' }).fill('vpnLegacyExceptions_$$timestamp$$.csv');
    await page.getByRole('textbox', { name: 'Description' }).fill('Members of the vpn legacy exceptions group, with extra LDAP fields');
    await page.getByRole('combobox', { name: 'Viewers group id' }).fill('basis:hr:employee:dept:10906:staff');
    await page.getByRole('option', { name: /Department:Networking \(10906\):Networking staff$/ }).click();
    await expect(page.getByRole('textbox', { name: 'Quartz cron' })).toBeVisible();
    await page.getByRole('textbox', { name: 'Quartz cron' }).fill('0 0 6 * * ?');
    await page.getByRole('textbox', { name: 'Email subject' }).fill('VPN Legacy Exceptions');
    await page.getByRole('textbox', { name: 'Email body' }).fill('Report: $$reportConfigName$$\nDescription: $$reportConfigDescription$$\n\nDear $$subjectName$$,\n\nFollow this link to the VPN legacy report: reportLink = $$reportLink$$');
    await page.getByLabel('Store report if no results').selectOption('false');
    await page.waitForTimeout(750); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'GSH script' }).fill('Group g = gsh_builtin_gshReportRuntime.ownerGroup\nGrouperReportData grouperReportData = gsh_builtin_gshReportRuntime.grouperReportData\n\ngrouperReportData.headers = [\'Row\', \'ID\', \'UID\', \'Name\', \'Email\']\ngrouperReportData.data = new ArrayList<String[]>()\n\ng.members.eachWithIndex { it, i ->\n    String[] row = [\n            i+1,\n            it.subject.getAttributeValue(\'employeenumber\'),\n            it.subject.getAttributeValue(\'uid\'),\n            it.subject.getAttributeValue(\'cn\'),\n            it.subject.getAttributeValue(\'mail\'),\n    ]\n\n    grouperReportData.data << row\n}');
    await page.getByRole('button', { name: 'Save' }).click();

    /* run job */
    await expect(page.getByRole('cell', { name: 'Show more options' }).getByLabel('Show more options')).toBeVisible();
    await page.getByRole('cell', { name: 'Show more options' }).getByLabel('Show more options').click();
    await page.getByText('Run job now', { exact: true }).click();
    await page.getByRole('cell', { name: 'Show more options' }).getByLabel('Show more options').click();
    await page.getByRole('cell', { name: 'Daemon logs' }).getByLabel('Show more options').press('Escape');
    await page.getByRole('link', { name: 'vpnLegacyExceptions' }).click();
    /* the report runs asynchronously; reload until there is a report instance */
    await expect(async () => {
      await page.reload();
      await expect(page.getByRole('link', { name: 'View details' }).first()).toBeVisible({ timeout: 5000 });
    }).toPass({ timeout: 90_000 });
    await page.getByRole('link', { name: 'View details' }).first().click();
    await page.goto('https://localhost:8443/mail/');
    await expect(page.getByRole('link', { name: 'Report: vpnLegacyExceptions' }).first()).toBeVisible();
  });

});
