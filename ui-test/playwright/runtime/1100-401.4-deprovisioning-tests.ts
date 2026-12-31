import { test, expect, Page } from '@playwright/test';
import path from 'path';

const authFile = path.join(__dirname, '.auth', 'user-1100.json');

/* requires 1000-401.3 to have run first, for ref:certs:network_aup_acknowledged */
const deprovisioningConfig = `deprovisioning.enable = true
deprovisioning.affiliations = employees, students
deprovisioning.affiliation_employees.groupNameMeansInAffiliation = ref:role:all_facstaff
deprovisioning.affiliation_students.groupNameMeansInAffiliation = basis:sis:prog_status:all:ac
`;

async function openAupGroup(page: Page) {
  await page.goto('https://localhost:8443/grouper/');
  await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*ref$/ }).click();
  await page.getByRole('link', { name: /Certifications/ }).click();
  await page.getByRole('link', { name: /Network Acceptable Use Policy/ }).first().click();
}

test.describe.serial('vpnDeprovisioning', () => {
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

  test('401.4-VPN access control - create deprovisioning groups', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*etc$/ }).click();
    await page.getByRole('link', { name: /deprovisioning/ }).click();

    for (const name of [
      'managersWhoCanDeprovision_employees',
      'managersWhoCanDeprovision_students',
      'usersWhoHaveBeenDeprovisioned_employees',
      'usersWhoHaveBeenDeprovisioned_students',
    ]) {
      await page.locator('.left-column').getByRole('button', { name: 'Create new group' }).click();
      await page.getByRole('textbox', { name: 'Group name' }).fill(name);
      await page.getByRole('button', { name: 'Save' }).click();
      await expect(page.getByText('Success: the group was created')).toBeVisible();
      /* back to the folder for the next group */
      await page.getByRole('link', { name: 'deprovisioning', exact: true }).click();
    }
  });

  test('401.4-VPN access control - enable deprovisioning', async ({ page }) => {
    await page.goto('https://localhost:8443/grouper/');
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Configure' }).click();
    await page.getByRole('link', { name: 'Configuration files' }).click();
    await page.getByText('Config actions').click();
    await page.getByRole('link', { name: 'Import config file' }).click();
    await page.getByText('Copy/paste configuration entries').click();
    await page.locator('#configFileSelect').selectOption('grouper.properties');
    await page.locator('#configInputCopyPasteId').fill(deprovisioningConfig);
    await page.getByRole('button', { name: 'Submit' }).or(page.getByRole('link', { name: 'Submit' })).click();
    await expect(page.getByText(/properties uploaded to grouper.properties/)).toBeVisible({ timeout: 30_000 });

    /* the Deprovisioning link only appears once enabled; the config cache can take a bit to refresh */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await expect(async () => {
      await page.reload();
      await expect(page.getByRole('link', { name: 'Deprovisioning' })).toBeVisible({ timeout: 2000 });
    }).toPass({ timeout: 90_000 });
  });

  test('401.4-VPN access control - deprovision a user', async ({ page }) => {
    /* simulate that rkirby has VPN access */
    await openAupGroup(page);
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('rkirby');
    await page.getByRole('option', { name: /\(rkirby\)/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('Success: entity was added to')).toBeVisible();

    /* deprovision as an employee */
    await page.locator('#leftMenuMiscellaneousLink').click();
    await page.getByRole('link', { name: 'Deprovisioning' }).click();
    await page.getByLabel('Affiliation').selectOption('employees');
    await page.getByText('Deprovisioning actions').click();
    await page.getByText(/^Deprovision user$/i).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('rkirby');
    await page.getByRole('option', { name: /\(rkirby\)/ }).click();
    await page.getByRole('button', { name: 'View user access to deprovision' }).or(page.getByRole('link', { name: 'View user access to deprovision' })).click();

    /* only direct memberships are listed; the loader removes the basis group, so leave it unchecked */
    await expect(page.getByText('Network Acceptable Use Policy (AUP) acknowledged (ref)')).toBeVisible();
    await page.getByRole('row', { name: /basis/ }).getByRole('checkbox').uncheck();
    await page.getByText('Deprovision user and remove access').click();
    await expect(page.getByText('Success: the user was deprovisioned')).toBeVisible();

    /* rkirby is no longer in the AUP group */
    await openAupGroup(page);
    await page.getByRole('tab', { name: 'Members' }).click();
    await expect(page.locator('#groupFilterResultsId')).not.toContainText('Kirby');
  });

  test('401.4-VPN access control - block deprovisioned users', async ({ page }) => {
    await openAupGroup(page);
    await page.getByRole('button', { name: 'Show more actions for this' }).click();
    await page.getByRole('link', { name: 'Deprovisioning' }).click();
    await page.getByText('Deprovisioning actions').click();
    await page.getByText('Edit deprovisioning settings').click();
    await page.getByLabel('Affiliation').selectOption('employees');
    await page.getByLabel('Deprovisioning', { exact: true }).selectOption({ label: 'Yes, has direct deprovisioning configuration' });
    /* keep the defaults for the remaining settings */
    await page.locator('#submitId').click();
    await expect(page.getByText('Deprovisioning configuration was saved')).toBeVisible();

    /* rkirby can't be added back (don't try the self-service custom UI, it's a known bug) */
    await openAupGroup(page);
    await page.getByRole('button', { name: 'Add members' }).click();
    await page.getByRole('combobox', { name: 'Member name or ID' }).fill('rkirby');
    await page.getByRole('option', { name: /\(rkirby\)/ }).click();
    await page.getByRole('button', { name: 'Add', exact: true }).click();
    await expect(page.getByText('has been deprovisioned and is not eligible').first()).toBeVisible();
    await expect(page.getByText('Success: entity was added to')).toHaveCount(0);
  });
});
