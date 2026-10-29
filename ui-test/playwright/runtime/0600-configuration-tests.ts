import { test, expect } from '@playwright/test';
import path from 'path';

test('301.x-Configuration', async ({ page }) => {

  /* login */
  await page.goto('https://localhost:8443/grouper/');
  await expect(page.getByRole('button', { name: 'Login' })).toBeVisible();
  await page.getByRole('textbox', { name: 'Username' }).fill('banderson');
  await page.getByRole('textbox', { name: 'Password' }).fill('password');
  await page.getByRole('button', { name: 'Login' }).click();
  await expect(page.locator('#theTopContainer')).toContainText('Logged in as Bob Anderson');

  /* access configuration page for grouper.properties */
  await page.getByRole('link', { name: 'Miscellaneous' }).click();
  await page.getByRole('link', { name: 'Configure' }).click();
  await expect(page.getByRole('link', { name: 'Configuration files' })).toBeVisible();
  await page.getByRole('link', { name: 'Configuration files' }).click();
  await page.getByLabel('Config file').selectOption('GROUPER_PROPERTIES');
  await expect(page.getByRole('heading', { name: 'grouper.properties' })).toBeVisible();

  /* look up a property */
  await page.getByRole('textbox', { name: 'Enter text to filter' }).fill('grouper.config.hierarchy');
  await page.getByRole('button', { name: 'Apply filter' }).click();
  await expect(page.getByText('classpath:grouper.base.properties, classpath:gr... more')).toBeVisible();

  /* log out */
  await page.getByRole('link', { name: 'Log out' }).click();
});
