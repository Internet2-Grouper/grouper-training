import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0400.json');

test.describe.serial('accessPolicyGroups', () => {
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

  test('201.4-entitlementPolicyGroups', async ({ page }) => {
    /* navigate to the app folder */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();

    /* run the application template */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('service');
    await page.getByRole('textbox', { name: 'Key' }).fill('wiki');
    await page.getByRole('textbox', { name: 'Description' }).fill('Student wiki');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();

    /* run the policy template */
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki$/ })).toBeVisible();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('policyGroup');
    await page.getByRole('textbox', { name: 'Key' }).click();
    await page.getByRole('textbox', { name: 'Key' }).fill('wiki_user');
    await page.getByRole('textbox', { name: 'Description' }).click();
    await page.getByRole('textbox', { name: 'Description' }).fill('Access policy for student wiki');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();

    /* Add all students to allow */
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki_user_allow$/ })).toBeVisible();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki_user_allow$/ }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('ref:student:students');
    await page.getByText('ref:student:students').click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();

    /* Are there 3 members of the deny group? */
    await page.getByRole('link', { name: 'policy' }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki_user_deny$/ }).click();
    await expect(page.locator('#groupMembershipSummaryCellId')).toContainText('3 members');

    /* test external system */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'External systems (e.g. LDAP,' }).click();
    await page.getByRole('row', { name: 'demo Ldap Enabled Show more' }).getByLabel('Show more options').click();
    await page.getByRole('link', { name: 'Test' }).click();
    await expect(page.getByRole('alert')).toContainText('Success: grouper was able to connect to the external system');

    /* edit and create daemons for provisioner */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Provisioning' }).click();
    await page.getByRole('row', { name: 'eduPersonEntitlement Ldap' }).getByLabel('Show provisioner').click();
    await page.getByRole('link', { name: 'Edit provisioner' }).click();
    await page.getByRole('row', { name: 'Show advanced EL? EL? Default' }).getByLabel('True').check();
    await page.getByRole('row', { name: 'Add disabled full sync daemon' }).getByLabel('True').check();
    await page.getByRole('row', { name: 'Add disabled incremental sync' }).getByLabel('True').check();
    await page.getByRole('button', { name: 'Submit' }).click();

    /* Set provisioning on group */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*wiki_user$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Provisioning', exact: true }).click();
    await page.getByRole('row', { name: 'Show more options eduPersonEntitlement No No No No' }).getByLabel('Show more options').click();
    await page.getByRole('button', { name: 'Provision to' }).click();
    await page.getByRole('textbox', { name: 'Entitlement String' }).fill('http://sp.example.org/wiki');
    await page.getByRole('button', { name: 'Save' }).click();

    /* Run the provisioner */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Provisioning' }).click();
    await page.getByRole('row', { name: 'eduPersonEntitlement Ldap 0 0' }).getByLabel('Show provisioner').click();
    await page.getByRole('link', { name: 'Daemon - full' }).click();
    await page.getByRole('button', { name: 'Show more actions for this job' }).click();
    await page.getByText('Enable job', { exact: true }).click();
    await expect(page.getByText('Success: Daemon job enabled')).toBeVisible();
    /* enabling can start the job right away, and "Run job now" is not in the menu while it is running */
    await page.getByRole('button', { name: 'Show more actions for this job' }).click();
    await expect(page.getByText('Edit daemon', { exact: true })).toBeVisible();
    if (await page.getByText('Run job now', { exact: true }).isVisible()) {
      await page.getByText('Run job now', { exact: true }).click();
    }
    /* the job runs asynchronously; refresh the log until it completes */
    await expect(async () => {
      await page.getByRole('button', { name: 'Apply filter' }).click();
      await expect(page.getByRole('cell', { name: 'Success' })).toBeVisible({ timeout: 2000 });
    }).toPass({ timeout: 60_000 });

    /* Check in LDAP */
    await page.goto('https://localhost:8443/phpldapadmin/');
    await page.getByText('login').click();
    await page.locator('#password').fill('password');
    await page.getByRole('button', { name: 'Authenticate' }).click();
    await page.getByRole('link', { name: '+-' }).click();
    await page.getByRole('link', { name: '+-' }).nth(2).click();
    await expect(page.getByRole('link', { name: 'uid=aalexan2' })).toBeVisible();
    await page.getByRole('link', { name: 'uid=aalexan2' }).click();
    await expect(page.getByRole('link', { name: 'eduPersonEntitlement' })).toBeVisible();
    await expect(page.locator('#new_values_edupersonentitlement_0')).toBeVisible();
  });

});
