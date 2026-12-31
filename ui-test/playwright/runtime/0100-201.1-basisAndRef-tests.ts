import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0100.json');

test.describe.serial('basisAndRefGroups', () => {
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

  test('201.1.1-basisAndRefGroups01', async ({ page }) => {
    /* navigate to the app folder */
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*app$/ }).click();

    /* verify basis groups exist */
    await page.getByRole('textbox', { name: 'Search' }).click();
    await page.getByRole('textbox', { name: 'Search' }).click();
    await page.getByRole('textbox', { name: 'Search' }).fill('basis:sis:prog_status:year:ac');
    await page.getByRole('textbox', { name: 'Search' }).press('Enter');
    await expect(page.getByText('Showing 1-6 of 6')).toBeVisible();

    /* create folder */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Create new folder' }).click();
    await page.getByRole('textbox', { name: 'Folder name' }).click();
    await page.getByRole('textbox', { name: 'Folder name' }).fill('student');
    await page.getByRole('button', { name: 'Save' }).click();

    /* create group */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('students');
    await page.getByRole('textbox', { name: 'Description' }).click();
    await page.getByRole('textbox', { name: 'Description' }).fill('This group contains all students for the purpose of access control. Members automatically get access to a broad selection of student services. You can view where this group is in use by selecting "This group\'s memberships in other groups" under the "More" tab');
    await page.getByRole('button', { name: 'Save' }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Types' }).click();
    await page.getByRole('button', { name: 'Show type actions' }).click();
    await page.getByRole('link', { name: 'Edit type settings' }).click();
    await page.getByLabel('Type name').selectOption('ref');
    await page.getByLabel('Type', { exact: true }).selectOption('true');
    await page.getByRole('textbox', { name: 'Data owner' }).click();
    await page.getByRole('textbox', { name: 'Data owner' }).fill('Registrar');
    await page.getByRole('textbox', { name: 'Member description' }).click();
    await page.getByRole('textbox', { name: 'Member description' }).fill('All student subjects for the purpose of access control');
    await page.getByRole('button', { name: 'Save' }).click();

    /* import basis AC */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Import members' }).click();
    await page.getByText('Copy/paste a list of member').click();
    await page.getByRole('textbox', { name: 'Enter member IDs' }).click();
    await page.getByRole('textbox', { name: 'Enter member IDs' }).fill('basis:sis:prog_status:year:ac:2027\nbasis:sis:prog_status:year:ac:2028\nbasis:sis:prog_status:year:ac:2029\nbasis:sis:prog_status:year:ac:2030');
    await page.getByRole('button', { name: 'Validate entities' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.locator('#grouperMainContentDivId')).toContainText('Before importing, the membership count was 0 and is now 4.');
    await page.getByRole('link', { name: 'OK' }).click();
    /* the summary count can be delayed, so reload until it is updated */
    await expect(async () => {
      await page.reload();
      await expect(page.locator('#groupMembershipSummaryCellId')).toContainText('1204 members', { timeout: 5000 });
    }).toPass({ timeout: 90_000 });

    /* check count */
    await page.getByRole('tab', { name: 'Members' }).click();
    await page.getByLabel('Membership type').selectOption('IMMEDIATE');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-4 of 4');
    await page.getByLabel('Membership type').selectOption('NONIMMEDIATE');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1200');

    /* add basis CM */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:sis:prog_status:year:cm:2026');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Student Information/ }).click();
    await page.getByRole('textbox', { name: 'End date' }).click();
    await page.getByRole('textbox', { name: 'End date' }).click();
    await page.getByRole('textbox', { name: 'End date' }).press('Tab');
    await page.getByRole('textbox', { name: 'End date' }).fill('2027-12-31T17:00'); /* same date as the lesson; must be in the future or the group drops out of the count */
    await page.getByRole('button', { name: 'Add', exact: true }).click();
  });


  test('201.1.2-basisAndRefGroups02', async ({ page }) => {
    await page.goto('https://localhost:8443/');
    await page.getByRole('link', { name: 'Grouper', exact: true }).click();

    await page.locator('#theTopContainer img').first().click();
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*Root$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*student$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*students$/ }).click();
  
    /* add ac:no_year */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:sis:prog_status:year:ac:no_year');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Student Information/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1556');

    /* add all:es */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:sis:prog_status:all:es');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Student Information/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1580');

    /* create transfer student group */
    await page.getByRole('link', { name: 'student' }).click();
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('Transfer Student');
    await page.getByRole('checkbox', { name: 'Edit the ID' }).check();
    await page.getByRole('textbox', { name: 'Group ID' }).click();
    await page.getByRole('textbox', { name: 'Group ID' }).fill('transfer_student');
    await page.getByRole('textbox', { name: 'Description' }).click();
    await page.getByRole('textbox', { name: 'Description' }).fill('Students recently transferred but not yet in SIS');
    await page.getByRole('button', { name: 'Save' }).click();
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Types' }).click();
    await page.getByRole('button', { name: 'Show type actions' }).click();
    await page.getByRole('link', { name: 'Edit type settings' }).click();
    await page.getByLabel('Type name').selectOption('manual');
    await page.getByLabel('Type', { exact: true }).selectOption('true');
    await page.getByRole('textbox', { name: 'Data owner' }).click();
    await page.getByRole('textbox', { name: 'Data owner' }).fill('Registrar');
    await page.getByRole('textbox', { name: 'Member description' }).click();
    await page.getByRole('textbox', { name: 'Member description' }).fill('Ad-hoc recent transfer students not yet in SIS');
    await page.getByRole('button', { name: 'Save' }).click();

    /* add subjects to transfer_student */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Import members' }).click();
    await page.getByRole('radio', { name: 'Copy/paste a list of member' }).check();
    await page.getByRole('textbox', { name: 'Enter member IDs' }).click();
    await page.getByRole('textbox', { name: 'Enter member IDs' }).fill('whawkins\nhyoung\njmejia');
    await page.getByRole('button', { name: 'Validate entities' }).click();
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.locator('#grouperMainContentDivId')).toContainText('You successfully added');
    await page.getByRole('link', { name: 'OK' }).click();

    /* Add transfer_student to students */
    await page.getByRole('link', { name: 'Root' }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*student$/ }).click();
    await page.getByRole('link', { name: /^[\uE000-\uF8FF]?\s*students$/ }).click();
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('ref:student:transfer_student');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*ref:student:Transfer Student/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1583');

    /* add leave of absence */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('basis:sis:prog_status:all:la');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*basis:Student Information/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.locator('#groupFilterResultsId')).toContainText('Showing 1-50 of 1612');
  
    /* visualization */
    await page.getByRole('button', { name: 'Show more actions for this group' }).click();
    await page.getByRole('link', { name: 'Visualization' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('jmejia');
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*Jennifer Mejia \(jmejia\)/ }).click();
    await page.getByRole('button', { name: 'Generate' }).click();
    await expect(page.locator('#vis-copy-dot-output-btn')).toContainText('fullscreen');
  });

});
