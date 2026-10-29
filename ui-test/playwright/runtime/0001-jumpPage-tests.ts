import { test, expect } from '@playwright/test';


test('jumpPage', async ({ page }) => {
  await page.goto('https://localhost:8443/');
});

test('ldapBrowser', async ({ page }) => {
  await page.goto('https://localhost:8443/');
  await page.getByRole('link', { name: 'LDAP manager' }).click();
  await page.getByRole('link', { name: 'login' }).first().click();
  await page.locator('#login').fill('cn=root,dc=internet2,dc=edu');
  await page.locator('#password').fill('password');
  await page.getByRole('button', { name: 'Authenticate' }).click();

  await page.getByRole('link', { name: '+-' }).click();
  await expect(page.getByRole('link', { name: '+-' })).toHaveCount(3);
  await page.getByRole('link', { name: '+-' }).nth(2).click();
  await expect(page.getByRole('link', { name: 'uid=banderson' })).toBeVisible();
  await page.getByRole('link', { name: 'uid=banderson' }).click();

  await expect(page.locator('#new_values_uid_0')).toBeVisible();
});


test('mailServer', async ({ page }) => {
  await page.goto('https://localhost:8443/');
  await page.getByRole('link', { name: 'Mail server' }).click();
  await expect(page.getByText('No messages in your mailbox')).toBeVisible();
  await page.getByText('25501002000 of').click();
});


test('grouperWiki', async ({ page }) => {
  await page.goto('https://localhost:8443/');
  await page.getByRole('link', { name: 'Grouper training wiki' }).click();
  await expect(page.getByRole('heading', { name: 'Grouper Training Environment' })).toBeVisible();
});


test('grouperMainPage', async ({ page }) => {
  await page.goto('https://localhost:8443/');
  await page.getByRole('link', { name: 'Grouper', exact: true }).click();
  await page.getByRole('textbox', { name: 'Username' }).click();
  await page.getByRole('textbox', { name: 'Username' }).fill('banderson');
  await page.getByRole('textbox', { name: 'Password' }).click();
  await page.getByRole('textbox', { name: 'Password' }).fill('password');
  await page.getByRole('button', { name: 'Login' }).click();
  await expect(page.locator('#theTopContainer')).toContainText('Logged in as Bob Anderson');
  //#theTopContainer > div.navbar.navbar-static-top > div > div > div.navbar-text.pull-right > a:nth-child(1)
});
