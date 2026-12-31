import { test, expect } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-0700.json');

test.describe.serial('notifications', () => {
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

  test('ruleNotification', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');

    /* add allowed emails in smtp system */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'External systems (e.g. LDAP,' }).click();
    await page.getByRole('row', { name: 'smtp' }).getByLabel('Show more options').click();
    await page.getByRole('link', { name: 'Edit details' }).click();
    await page.getByRole('textbox', { name: 'Group UUIDs/names email allow' }).fill('test:emailAddressAdmins');
    await page.getByRole('button', { name: 'Submit' }).click();

    /* create emailAddressAdmins */
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*test$/ }).click();
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('emailAddressAdmins');
    await page.getByRole('button', { name: 'Save' }).click();

    /* add member to emailAddressAdmins */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('dgilmore');
    await page.getByRole('option', { name: /Dawn Gilmore \(dgilmore\)/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();

    /* create testNotifications */
    await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
    await page.getByRole('textbox', { name: 'Group name' }).fill('testNotifications');
    await page.getByRole('button', { name: 'Save' }).click();

    /* add rule */
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Rules' }).click();
    await page.getByRole('button', { name: 'Show rules actions' }).click();
    await page.getByRole('link', { name: 'Add rule' }).click();
    await page.getByLabel('Rule pattern').selectOption('SendEmailAfterNewMembership');
    await page.getByRole('textbox', { name: 'Email addresses' }).fill('test:emailAddressAdmins@grouper, banderson@example.edu');
    await page.getByRole('textbox', { name: 'Email subject' }).fill('Person was added to group ${groupName}');
    await page.getByRole('textbox', { name: 'Email body' }).fill('Hello, Just letting you know ${safeSubject.name} was added to the group ${groupDisplayExtension}. Regards.');
    await page.getByRole('button', { name: 'Save' }).click();

    /* add member */
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('dbrown');
    await expect(page.getByText('Douglas Brown (dbrown)').first()).toBeVisible();
    await page.getByRole('option', { name: /^[\uE000-\uF8FF]?\s*Douglas Brown \(dbrown\)/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();

    /* run the rules daemon */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Daemon jobs' }).click();
    await page.getByRole('textbox', { name: 'Filter for' }).fill('CHANGE_LOG_consumer_grouperRules');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await page.getByRole('link', { name: 'CHANGE_LOG_consumer_grouperRules' }).click();
    await page.getByRole('button', { name: 'Show more actions for this job' }).click();
    await page.getByText('Run job now', { exact: true }).click();

    /* check the email */
    await page.goto('https://localhost:8443/mail/');
    /* the change log daemon sends it, which can take a minute or two */
    await expect(async () => {
      await page.reload();
      await expect(page.getByRole('link', { name: 'Person was added to group test:testNotifications'})).toBeVisible({ timeout: 5000 });
    }).toPass({ timeout: 120_000 });
  });


  test('notificationJob', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    /* create job */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Daemon jobs' }).click();
    await page.getByRole('button', { name: 'Show daemon actions' }).click();
    await page.getByRole('link', { name: 'Add daemon' }).click();
    await page.getByRole('textbox', { name: 'Config id' }).fill('testDailyEmail');
    await page.getByLabel('Daemon type').selectOption('edu.internet2.middleware.grouper.app.daemon.GrouperDaemonOtherJobNotificationConfiguration');
    await page.waitForTimeout(750); /* let the form's ajax re-render finish */
    await page.getByLabel('Email type').selectOption('summary');
    await page.waitForTimeout(750); /* let the form's ajax re-render finish */
    await page.getByLabel('Population type').selectOption('groupMembership');
    await page.waitForTimeout(750); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Name of group', exact: true }).fill('test:testNotifications');
    await page.getByRole('textbox', { name: 'Name of group to email summary' }).fill('test:emailAddressAdmins');
    await page.getByRole('cell', { name: 'True True False False* Only' }).getByLabel('True').check();
    await page.waitForTimeout(750); /* let the form's ajax re-render finish */
    await page.getByRole('textbox', { name: 'Template of email subject' }).fill('People who need training');
    await page.getByRole('textbox', { name: 'Template of email body' }).fill('<html>\nhello ${subject_name},\n <br /><br />\nThis many people have issues: ${size(listOfRecordMaps)}\n <br /><br /><ul>\n$$ for (var recordMap : listOfRecordMaps) {\n<li>Record subject ID: ${recordMap.get(\'subject_description\')} </li>\n$$ }\n</ul>\n</html>');
    await expect(page.getByRole('textbox', { name: 'Template of email subject' })).toHaveValue('People who need training');
    await page.getByRole('button', { name: 'Submit' }).click();

    /* run job */
    await page.getByRole('textbox', { name: 'Filter for' }).fill('OTHER_JOB_testDailyEmail');
    await page.getByRole('button', { name: 'Apply filter' }).click();
    await page.getByRole('link', { name: 'OTHER_JOB_testDailyEmail' }).click();
    await page.getByRole('button', { name: 'Show more actions for this job' }).click();
    await page.getByText('Run job now', { exact: true }).click();

    /* check email */
    await page.goto('https://localhost:8443/mail/');
    await expect(async () => {
      await page.reload();
      await expect(page.getByRole('link', { name: 'People who need training'})).toBeVisible({ timeout: 2000 });
    }).toPass({ timeout: 10_000 });

    /* hard to get the right element in the actual email, weird mailpit DOM */
  });
});
