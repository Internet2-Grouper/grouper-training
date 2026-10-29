import { test, expect } from '@playwright/test';
import path from 'path';

test('301.2-Diagnostics', async ({ page }) => {
  /* WS health check trivial */
  await page.goto('https://localhost:8443/grouper-ws/status?diagnosticType=trivial');
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();
  await expect(page.locator('pre')).toContainText('SUCCESS memoryTest: Allocating 100000 bytes to an array to make sure not out of memory');

  /* UI health check trivial (should require login) */
  await page.goto('https://localhost:8443/grouper/status?diagnosticType=trivial');
  await expect(page.getByRole('button', { name: 'Login' })).toBeVisible();
  await page.getByRole('textbox', { name: 'Username' }).fill('banderson');
  await page.getByRole('textbox', { name: 'Password' }).fill('password');
  await page.getByRole('button', { name: 'Login' }).click();
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();
  await expect(page.locator('pre')).toContainText('SUCCESS memoryTest: Allocating 100000 bytes to an array to make sure not out of memory');

  /* UI health check DB (could be either 'from database' or 'from cache'. Is it really a db test if it's from the cache?? */
  await page.goto('https://localhost:8443/grouper/status?diagnosticType=db');
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();
  await expect(page.locator('pre')).toContainText('SUCCESS dbTest_grouper: Retrieved object from ');

  /* UI health check sources */
  await page.goto('https://localhost:8443/grouper/status?diagnosticType=sources');
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();
  await expect(page.locator('pre')).toContainText('SUCCESS source_eduLDAP: Searched for subject by id:');

  /* UI health check all */
  await page.goto('https://localhost:8443/grouper/status?diagnosticType=all');
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();

  /* UI health check changelogTemp */
  await page.goto('https://localhost:8443/grouper/status?diagnosticType=daemonJobsOnly&includeOnly=loader_CHANGE_LOG_changeLogTempToChangeLog');
  await expect(page.getByRole('heading', { name: 'Grouper status SUCCESS' })).toBeVisible();
  await expect(page.locator('pre')).toContainText('SUCCESS loader_CHANGE_LOG_changeLogTempToChangeLog');

  /* Instrumentation page */
  await page.goto('https://localhost:8443/grouper/grouperUi/app/UiV2Main.index?operation=UiV2Main.indexMain');
  await page.getByRole('link', { name: 'Miscellaneous' }).click();
  await page.getByRole('link', { name: 'Instrumentation' }).click();
  await expect(page.getByRole('heading', { name: 'Instrumentation' })).toBeVisible();

  /* Attestation page */
  await page.locator('#leftMenuMiscellaneousLink').click();
  await page.getByRole('link', { name: 'Attestation' }).click();
  await expect(page.getByRole('heading', { name: 'Groups that need attestation' })).toBeVisible();

  /* Daemon jobs page - no jobs have error */
  await page.locator('#leftMenuMiscellaneousLink').click();
  await page.getByRole('link', { name: 'Daemon jobs' }).click();
  await page.getByLabel('Filter status').selectOption('ANY_ERROR');
  await page.getByRole('button', { name: 'Apply filter' }).click();
  await expect(page.getByRole('alert')).toContainText('No results found');

  /* Jexl script tester, add banderson to ACL */
  await page.locator('#leftMenuMiscellaneousLink').click();
  await page.getByRole('link', { name: 'JEXL script tester' }).click();
  await expect(page.getByText('User must be in etc:')).toBeVisible();
  await page.locator('#root li').filter({ hasText: 'etc' }).locator('i').first().click();
  await page.getByRole('treeitem', { name: /^[\uE000-\uF8FF]?\s*jexlScriptTestingGroup$/ }).click();
  await page.getByRole('button', { name: 'Add members' }).click();
  await page.getByRole('combobox', { name: 'Member name or ID' }).fill('banderson');
  await page.getByText('Bob Anderson (banderson)').click();
  await page.getByRole('button', { name: 'Add', exact: true }).click();

  /* Jexl script tester, can access */
  await page.getByRole('link', { name: 'Miscellaneous' }).click();
  await page.getByRole('link', { name: 'JEXL script tester' }).click();
  await expect(page.getByText('The script will be executed')).toBeVisible();

  /* Try a provisioner group metadata test */
  await page.getByLabel('Script type').selectOption('PROVISIONING_GROUP_TRANSLATION');
  await page.getByLabel('Example').selectOption('METADATA_OVERRIDE');
  await page.getByRole('button', { name: 'Submit' }).click();
  await expect(page.getByText('java.lang.String: true')).toBeVisible();
  await page.getByRole('link', { name: 'Log out' }).click();
});
