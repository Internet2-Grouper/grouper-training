import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-1000.json');

/* the custom UI config from the lesson, importable into grouper.properties */
const customUiConfig = `grouperCustomUI.network_aup_acknowledge.cuQuery.0.fieldNames = members
grouperCustomUI.network_aup_acknowledge.cuQuery.0.groupName = ref:certs:network_aup_acknowledged
grouperCustomUI.network_aup_acknowledge.cuQuery.0.label = Already in group
grouperCustomUI.network_aup_acknowledge.cuQuery.0.userQueryType = grouper
grouperCustomUI.network_aup_acknowledge.cuQuery.0.variableToAssign = cu_isEnrolled
grouperCustomUI.network_aup_acknowledge.cuQuery.0.variableType = boolean
grouperCustomUI.network_aup_acknowledge.cuQuery.1.bindVar0 = \${group.id}
grouperCustomUI.network_aup_acknowledge.cuQuery.1.bindVar0Type = string
grouperCustomUI.network_aup_acknowledge.cuQuery.1.bindVar1 = \${subject.id}
grouperCustomUI.network_aup_acknowledge.cuQuery.1.bindVar1Type = string
grouperCustomUI.network_aup_acknowledge.cuQuery.1.configId = grouper
grouperCustomUI.network_aup_acknowledge.cuQuery.1.groupName = ref:certs:network_aup_acknowledged
grouperCustomUI.network_aup_acknowledge.cuQuery.1.label = create time
grouperCustomUI.network_aup_acknowledge.cuQuery.1.query = select to_char(to_timestamp(membership_create_time/1e3), 'MM/DD/YYYY HH24:MI') AS membership_create_time from grouper_memberships_all_v v join grouper_members s on v.member_id = s.id where owner_group_id = ? and s.subject_id = ? and s.subject_source = 'eduLDAP' and mship_type = 'immediate' and immediate_mship_enabled = 'T'
grouperCustomUI.network_aup_acknowledge.cuQuery.1.userQueryType = sql
grouperCustomUI.network_aup_acknowledge.cuQuery.1.variableToAssign = cu_mshipCreateTime
grouperCustomUI.network_aup_acknowledge.cuQuery.1.variableType = string
grouperCustomUI.network_aup_acknowledge.cuQuery.2.bindVar0 = \${group.id}
grouperCustomUI.network_aup_acknowledge.cuQuery.2.bindVar0Type = string
grouperCustomUI.network_aup_acknowledge.cuQuery.2.bindVar1 = \${subject.id}
grouperCustomUI.network_aup_acknowledge.cuQuery.2.bindVar1Type = string
grouperCustomUI.network_aup_acknowledge.cuQuery.2.configId = grouper
grouperCustomUI.network_aup_acknowledge.cuQuery.2.groupName = ref:certs:network_aup_acknowledged
grouperCustomUI.network_aup_acknowledge.cuQuery.2.label = expiration time
grouperCustomUI.network_aup_acknowledge.cuQuery.2.query = select to_char(to_timestamp(immediate_mship_disabled_time/1e3), 'MM/DD/YYYY HH24:MI') AS immediate_mship_disabled_time from grouper_memberships_all_v v join grouper_members s on v.member_id = s.id where owner_group_id = ? and s.subject_id = ? and s.subject_source = 'eduLDAP' and mship_type = 'immediate' and immediate_mship_enabled = 'T'
grouperCustomUI.network_aup_acknowledge.cuQuery.2.userQueryType = sql
grouperCustomUI.network_aup_acknowledge.cuQuery.2.variableToAssign = cu_mshipExpireTime
grouperCustomUI.network_aup_acknowledge.cuQuery.2.variableType = string
grouperCustomUI.network_aup_acknowledge.cuTextConfig.0.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.0.text = https://localhost:8443/demo/customUi/aup/networking-logo.png
grouperCustomUI.network_aup_acknowledge.cuTextConfig.0.textType = logo
grouperCustomUI.network_aup_acknowledge.cuTextConfig.1.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.1.text = <a href="https://localhost:8443/demo/customUi/aup/aup.html">Acceptable Use Policy</a>
grouperCustomUI.network_aup_acknowledge.cuTextConfig.1.textType = helpLink
grouperCustomUI.network_aup_acknowledge.cuTextConfig.2.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.2.text = <h1>Acknowledgement of acceptable use policy</h1>
grouperCustomUI.network_aup_acknowledge.cuTextConfig.2.textType = header
grouperCustomUI.network_aup_acknowledge.cuTextConfig.3.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.3.text = <p>In order to access the campus network, you need to agree to our <a href="https://localhost:8443/demo/customUi/aup/aup.html">acceptable use policy</a>. By clicking the Acknowledge button, you affirm you have read and agree to the network Acceptable Use Policy.</p>
grouperCustomUI.network_aup_acknowledge.cuTextConfig.3.textType = instructions1
grouperCustomUI.network_aup_acknowledge.cuTextConfig.4.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.4.textBoolean = true
grouperCustomUI.network_aup_acknowledge.cuTextConfig.4.textType = enrollButtonShow
grouperCustomUI.network_aup_acknowledge.cuTextConfig.5.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.5.text = Click Acknowledge to affirm acceptance of the policy
grouperCustomUI.network_aup_acknowledge.cuTextConfig.5.textType = enrollmentLabel
grouperCustomUI.network_aup_acknowledge.cuTextConfig.6.index = 10
grouperCustomUI.network_aup_acknowledge.cuTextConfig.6.text = Acknowledge
grouperCustomUI.network_aup_acknowledge.cuTextConfig.6.textType = enrollButtonText
grouperCustomUI.network_aup_acknowledge.cuTextConfig.7.index = 20
grouperCustomUI.network_aup_acknowledge.cuTextConfig.7.script = \${cu_isEnrolled}
grouperCustomUI.network_aup_acknowledge.cuTextConfig.7.text = <p>You have already acknowledged the AUP, on \${cu_isEnrolled ? cu_mshipCreateTime : 'Never'}. Your enrollment will expire on \${cu_isEnrolled ? cu_mshipExpireTime : 'Never'}</p>
grouperCustomUI.network_aup_acknowledge.cuTextConfig.7.textType = instructions1
grouperCustomUI.network_aup_acknowledge.groupUUIDOrName = ref:certs:network_aup_acknowledged
grouperCustomUI.network_aup_acknowledge.numberOfQueries = 3
grouperCustomUI.network_aup_acknowledge.numberOfTextConfigs = 8
`;

test.describe.serial('vpnCustomUi', () => {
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

  test('401.3-VPN access control - create AUP reference group', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');

    /* create folder */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Create new folder' }).click();
    await page.getByRole('textbox', { name: 'Folder name' }).fill('Certifications');
    await page.getByLabel('Edit the ID').check();
    await page.getByRole('textbox', { name: 'Folder ID' }).fill('certs');
    await page.getByRole('textbox', { name: 'Description' }).fill('Groups of users with specific acknowledgements, certifications, training completions, etc.');
    await page.getByRole('button', { name: 'Save' }).click();

    /* create group */
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('Network Acceptable Use Policy (AUP) acknowledged');
    await page.getByLabel('Edit the ID').check();
    await page.getByRole('textbox', { name: 'Group ID' }).fill('network_aup_acknowledged');
    await page.getByRole('textbox', { name: 'Description' }).fill('Users who have attested they have read and accepted the AUP document at http://example.edu/aup');
    await page.getByRole('button', { name: 'Save' }).click();
    await expect(page.getByText('Users who have attested they have read and accepted the AUP document')).toBeVisible();

    /* object type ref */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Types' }).click();
    await page.getByRole('button', { name: 'Show type actions' }).click();
    await page.getByRole('link', { name: 'Edit type settings' }).click();
    await page.getByLabel('Type name').selectOption('ref');
    await page.getByLabel('Type', { exact: true }).selectOption('true');
    await page.getByRole('button', { name: 'Save' }).click();

    /* grant OPTIN to EveryEntity */
    await page.getByRole('tab', { name: 'Privileges' }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('EveryEntity');
    await page.getByRole('option', { name: /EveryEntity/ }).first().click();
    await page.getByLabel('Custom privileges').check();
    await page.getByLabel('OPTIN').check();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();
  });

  test('401.3-VPN access control - create expiration rules', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('link', { name: /Certifications/ }).click();
    await page.getByRole('link', { name: /Network Acceptable Use Policy/ }).first().click();

    /* add disabled date on membership */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Rules' }).click();
    await page.getByRole('button', { name: 'Show rules actions' }).click();
    await page.getByRole('link', { name: 'Add rule' }).click();
    await page.getByLabel('Rule pattern').selectOption('AddDisabledDateOnMembership');
    await page.getByLabel('Expire after X days').fill('365');
    await page.getByRole('button', { name: 'Save' }).click();

    /* send email due to disabled date */
    await page.getByRole('button', { name: 'Show rules actions' }).click();
    await page.getByRole('link', { name: 'Add rule' }).click();
    await page.getByLabel('Rule pattern').selectOption('SendEmailDueToDisabledDate');
    await page.getByLabel('Minimum days in the future').fill('0');
    await page.getByLabel('Maximum days in the future').fill('7');
    await page.getByRole('textbox', { name: 'Email addresses' }).fill('${safeSubject.emailAddress}');
    await page.getByRole('textbox', { name: 'Email subject' }).fill('Please re-acknowledge the Networking Acceptable Use Policy');
    await page.getByRole('textbox', { name: 'Email body' }).fill("You will lose access to VPN networking on ${ruleElUtils.formatDate(membershipDisabledTimestamp, 'yyyy/MM/dd')}, unless you read and acknowledge the latest AUP. Please go to https://localhost:8443/grouper/grouperUi/app/UiV2Main.indexCustomUi?operation=UiV2CustomUi.customUiGroup&groupId=${groupId} to access the form.");
    await page.getByRole('button', { name: 'Save' }).click();

    await expect(page.locator('#grouperMainContentDivId')).toContainText('Add disabled date on membership');
    await expect(page.locator('#grouperMainContentDivId')).toContainText('Membership will expire in 0 to 7 days');
  });

  test('401.3-VPN access control - import custom UI config', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Configure' }).click();
    await page.getByRole('link', { name: 'Configuration files' }).click();
    await page.getByText('Config actions').click();
    await page.getByRole('link', { name: 'Import config file' }).click();
    await page.getByText('Copy/paste configuration entries').click();
    await page.locator('#configFileSelect').selectOption('grouper.properties');
    await page.locator('#configInputCopyPasteId').fill(customUiConfig);
    await page.getByRole('button', { name: 'Submit' }).or(page.getByRole('link', { name: 'Submit' })).click();
    await expect(page.getByText('Success: 56 properties uploaded to grouper.properties.')).toBeVisible({ timeout: 30_000 });

    /* review the imported config; the config cache can take a bit to refresh */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Custom UI (admin)' }).click();
    await expect(async () => {
      await page.getByText('Actions').first().click();
      await page.getByRole('link', { name: 'View Custom UI configs' }).click();
      await expect(page.getByRole('cell', { name: 'network_aup_acknowledge' })).toBeVisible({ timeout: 2000 });
    }).toPass({ timeout: 90_000 });
    await expect(page.getByRole('row', { name: /network_aup_acknowledge Enabled/ })).toBeVisible();
  });

  test('401.3-VPN access control - acknowledge through the custom UI', async ({ browser }) => {
    /* the custom UI is reached through the group id, which is what the reminder email links to */
    const adminContext = await browser.newContext({ ignoreHTTPSErrors: true, storageState: authFile });
    const adminPage = await adminContext.newPage();
    await adminPage.goto('https://localhost:8443/grouper/');
    await adminPage.locator('#leftMenuMiscellaneousLink').click();
    await adminPage.getByRole('link', { name: 'Custom UI (admin)' }).click();
    await adminPage.getByText('Actions').first().click();
    await adminPage.getByRole('link', { name: 'View Custom UI configs' }).click();
    const runHref = await adminPage.locator('a[href*="UiV2CustomUi.customUiGroup"]').getAttribute('href');
    await adminContext.close();
    expect(runHref).toContain('UiV2CustomUi.customUiGroup&groupId=');

    /* a regular user, not a Grouper admin, acknowledges the AUP */
    const context = await browser.newContext({ ignoreHTTPSErrors: true, storageState: undefined });
    const page = await context.newPage();
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('textbox', { name: 'Username' }).fill('dgilmore');
    await page.getByRole('textbox', { name: 'Password' }).fill('password');
    await page.getByRole('button', { name: 'Login' }).click();
    await expect(page.locator('#theTopContainer')).toContainText('Logged in as Dawn Gilmore');

    await page.goto('https://localhost:8443/grouper/grouperUi/app/UiV2Main.indexCustomUi?' + runHref!.replace(/^\?/, ''));
    await expect(page.getByRole('heading', { name: 'Acknowledgement of acceptable use policy' })).toBeVisible();
    await expect(page.getByText('You have already acknowledged the AUP')).toHaveCount(0);
    await page.getByRole('button', { name: 'Acknowledge' }).click();
    await expect(page.getByText(/You have already acknowledged the AUP, on \d\d\/\d\d\/\d{4} \d\d:\d\d\. Your enrollment will expire on \d\d\/\d\d\/\d{4} \d\d:\d\d/)).toBeVisible();
    await context.close();
  });

  test('401.3-VPN access control - simulate expiration in 2 days', async ({ page }) => {
    /* the lesson does this in GSH; the UI equivalent is adding the member, then editing its end date */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('link', { name: /Certifications/ }).click();
    await page.getByRole('link', { name: /Network Acceptable Use Policy/ }).first().click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('jsmith');
    await page.getByRole('option', { name: /\(jsmith\)/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();

    /*
     * KNOWN ISSUE: the add-disabled-date rule fires again on this save and resets the end date to 365 days,
     * so no reminder email is sent and 'check reminder email' fails. Suspected Grouper bug; left failing.
     */
    await page.getByRole('tab', { name: 'Members' }).click();
    await page.getByRole('row', { name: /Joel Smith/ }).locator('a[href*="editMembership"]').first().evaluate(e => (e as HTMLElement).click());
    const end = new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toISOString().slice(0, 16); /* the form expects UTC */
    await page.locator('#member-end-date').fill(end);
    await page.getByRole('button', { name: 'Save' }).click();
    await expect(page.getByText('Success: membership is saved')).toBeVisible();
  });

  test('401.3-VPN access control - run rules daemon', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Daemon jobs' }).click();
    await page.getByRole('textbox', { name: 'Filter for' }).fill('OTHER_JOB_rules');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await page.getByRole('link', { name: 'OTHER_JOB_rules' }).click();
    await page.getByRole('button', { name: 'Show more actions for this job' }).click();
    await page.getByText('Run job now').click();
  });

  test('401.3-VPN access control - check reminder email', async ({ page }) => {
    await page.goto('https://localhost:8443/mail/');
    await expect(async () => {
      await page.reload();
      await expect(page.getByRole('link', { name: /Please re-acknowledge the Networking Acceptable Use Policy/ }).first()).toBeVisible({ timeout: 2000 });
    }).toPass({ timeout: 10_000 });
  });
});
