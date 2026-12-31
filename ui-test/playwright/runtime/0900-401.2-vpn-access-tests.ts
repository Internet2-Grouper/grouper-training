import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0900.json');

test.describe.serial('vpnApplication', () => {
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

  test('401.2-VPN access control - create policy', async ({ page }) => {
    /* navigate to the app folder */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();

    /* run the application template */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('service');
    await page.getByRole('textbox', { name: 'Key' }).fill('vpn');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();

    /* run the policy template */
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ })).toBeVisible();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('policyGroup');
    await page.getByRole('textbox', { name: 'Key' }).fill('vpn_authorized');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();

    /* Add facstaff to allow */
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_authorized_allow$/ })).toBeVisible();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_authorized_allow$/ }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('All Faculty/Staff');
    await page.getByRole('option', { name: /ref:role:All Faculty\/Staff/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();
  });

  test('401.2-VPN access control - create provisioner', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    /* create provisioner */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Provisioning', exact: true }).click();
    await page.getByText('Provisioning actions').click();
    await page.getByRole('link', { name: 'Add provisioner' }).click();
    await page.getByRole('textbox', { name: 'Configuration id' }).click();
    await page.getByRole('textbox', { name: 'Configuration id' }).fill('groupOfNames2');
    await page.getByLabel('Provisioner type').selectOption('edu.internet2.middleware.grouper.app.ldapProvisioning.LdapProvisionerConfiguration');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('Start with').selectOption('edu.internet2.middleware.grouper.app.ldapProvisioning.LdapProvisioningMembershipStartWith');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('External system config id').selectOption('demo');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('Ldap pattern').selectOption('groupOfNames');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('Ldap pattern').press('Tab');
    await page.getByRole('link', { name: 'groupOfNames' }).click();
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('Group DN type').selectOption('flat');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByLabel('User attributes type').selectOption('core');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Group search base DN' }).fill('ou=groups,dc=internet2,dc=edu');
    await page.getByRole('textbox', { name: 'RDN groups attribute' }).fill('cn');
    await page.getByLabel('RDN value for groups').selectOption('name');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Membership attribute default' }).fill('<emptyString>');
    await page.getByRole('textbox', { name: 'Object classes for groups' }).fill('groupOfNames');
    await page.getByRole('textbox', { name: 'Other group ldap attributes' }).fill('description');
    await page.getByRole('textbox', { name: 'Entity search base DN' }).fill('ou=people,dc=internet2,dc=edu');
    await page.getByRole('cell', { name: 'True True False False* If you' }).getByLabel('True').check();
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Matching search attribute' }).fill('uid');
    await page.getByLabel('Matching search attribute value for entities').selectOption('subjectIdentifier0');
    await page.waitForTimeout(2000); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Object classes for entities' }).fill('eduPerson');
    await expect(page.getByRole('button', { name: 'Continue' })).toBeVisible();
    await page.getByRole('button', { name: 'Continue' }).click();
    await expect(page.getByRole('button', { name: 'Submit' })).toBeVisible();
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.getByRole('link', { name: 'groupOfNames2' })).toBeVisible();
  });

  test('401.2-VPN access control - set group provisioning', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_authorized$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Provisioning', exact: true }).click();
    await page.getByRole('row', { name: 'groupOfNames2' }).getByLabel('Show more options').click();
    await page.getByRole('button', { name: 'Provision to' }).click();
  });

  test('401.2-VPN access control - run provisioner full sync', async ({ page }) => {
    /* the policy group is populated by the changelog daemon; an empty groupOfNames is rejected by ldap */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*vpn_authorized$/ }).click();
    await expect(async () => {
      await page.reload();
      await expect(page.locator('#groupMembershipSummaryCellId')).toContainText(/[1-9][\d,]* members/, { timeout: 2000 });
    }).toPass({ timeout: 60_000 });

    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Provisioning', exact: true }).click();
    await page.getByRole('row', { name: 'groupOfNames2 Ldap 0 0 0 Show' }).getByLabel('Show provisioner').click();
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
    await expect(page.getByRole('cell', { name: '1072', exact: true })).toBeVisible();
  });

  test('401.2-VPN access control - check group in ldap', async ({ page }) => {
    await page.goto('https://localhost:8443/phpldapadmin/');
    await page.getByText('login').click();
    await page.locator('#password').fill('password');
    await page.getByRole('button', { name: 'Authenticate' }).click();
    await page.getByRole('link', { name: '+-' }).click();
    await page.getByRole('link', { name: 'ou=groups (2)' }).click();
    await page.getByRole('link', { name: '+-' }).nth(1).click();
    await expect(page.getByRole('link', { name: 'cn=app:vpn:service:policy:' })).toBeVisible();
    await page.getByRole('link', { name: 'cn=app:vpn:service:policy:' }).click();
    await expect(page.locator('#new_values_cn_0')).toBeVisible();
    await expect(page.locator('#new_values_member_0')).toBeVisible();
  });
});
