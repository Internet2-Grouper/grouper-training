import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0300.json');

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

  test('201.2-accessPolicyGroups', async ({ page }) => {
    /* navigate to the app folder */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();

    /* run the application template */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('service');
    await page.getByRole('textbox', { name: 'Key' }).fill('gitlab');
    await page.getByRole('checkbox', { name: 'Edit friendly name' }).check();
    await page.getByRole('textbox', { name: 'Friendly Name' }).fill('GitLab');
    await page.getByRole('textbox', { name: 'Description' }).fill('Access policies for the ITS GitLab version control system');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.getByRole('link', { name: 'GitLab' })).toBeVisible();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();

    /* run the policy template */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Run template' }).click();
    await page.getByLabel('Template to run').selectOption('policyGroup');
    await page.getByRole('textbox', { name: 'Key' }).fill('gitlab_access');
    await page.getByRole('checkbox', { name: 'Edit friendly name' }).check();
    await page.getByRole('textbox', { name: 'Friendly Name' }).fill('GitLab Access');  
    await page.getByRole('textbox', { name: 'Description' }).fill('Overall access policy for the ITS GitLab version control system');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab Access_allow$/ })).toBeVisible();

    /* add all fac/staff and Research Computing to allow group */
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab Access_allow$/ }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('ref:role:all_facstaff');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*ref:role:All Faculty\/Staff/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:hr:employee:dept:10901:affiliate');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Human Resources:Employee:Department:Research Computing \(10901\):Research Computing affiliate/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();

    /* go back to the policy group */
    await page.getByRole('link', { name: 'policy', exact: true }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab Access$/ }).click();
    await page.getByRole('tab', { name: 'Members' }).click();

    /* check specific member; sleep to wait for the changelog to populate the group */
    await page.waitForTimeout(10000);
    await page.getByRole('textbox', { name: 'Member search' }).fill('Johnny Gardner');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await page.getByRole('row', { name: /Johnny Gardner/ }).getByRole('button', { name: 'Show more actions for this membership' }).click();
    await page.getByRole('link', { name: 'Trace membership' }).click();
    await expect(page.getByRole('paragraph').filter({ hasText: 'basis : Human Resources :' })).toBeVisible();
    await page.getByRole('link', { name: 'Back to group' }).click();

    /* Add Infrastructure staff to updaters */
    await page.getByRole('link', { name: 'GitLab', exact: true }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*security$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab Updaters$/ }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:hr:employee:dept:10903:staff');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Human Resources:Employee:Department:Infrastructure \(10903\):Infrastructure staff/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();

    /* navigate to allow group to check access */
    await page.getByRole('link', { name: 'GitLab' }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*service$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*policy$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*GitLab Access_allow$/ }).click();
    await page.getByRole('tab', { name: 'Privileges' }).click();
    await expect(page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*Ashley Castillo$/ })).toBeVisible();
  });

});
