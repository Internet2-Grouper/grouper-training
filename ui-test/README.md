# UI validation tests

Playwright tests that drive a running GTE container through a browser, to check that
the UI (and the training wiki content it links to) still matches what the curriculum
expects. `0001-jumpPage-tests.ts` covers basic smoke checks (login, LDAP browser,
mail catcher, wiki); the numbered files after it are scripted walkthroughs of the
training lessons (201.1, 201.2, ...).

## Layout

```
ui-test/
  docker-compose.yml
  playwright/
    Dockerfile           # build-time only
    files/
      package.json        # build-time: installed into the image via `npm install`
    runtime/
      playwright.config.ts  # bind-mounted at runtime, editable without a rebuild
      0001-jumpPage-tests.ts ... 0900-*-tests.ts   # run in filename order
```

`files/` holds what the image needs at *build* time. `runtime/` holds what the tests
need at *run* time -- it's bind-mounted into the container (see below), so it's never
baked into the image and never needs a rebuild to change.

## Running

```
docker compose up -d
docker compose exec playwright npx playwright test
docker compose down
```

`docker compose up -d` builds the `playwright` image (Node + Chromium, via the
official `mcr.microsoft.com/playwright` base image) and starts `grouper` which is the
GTE image. The `grouper` service has a healthcheck, and playwright won't start
running tests until the GTE UI is responding.

Test output, screenshots-on-failure, and traces land in
`/tests/runtime/test-results/` inside the `playwright` container. Pull a trace
out and view it with:

```
docker compose exec playwright npx playwright show-trace test-results/<test-name>/trace.zip
```

(or `docker cp` it out and run `npx playwright show-trace` locally if you have
Playwright installed on the host.)

## Why `network_mode: host` on the playwright service

The tests navigate to `https://localhost:8443/` instead of the docker-internal`grouper:443`.
That's deliberate: `localhost:8443` is exactly how a person actually accesses the
GTE -- it's what training docs, screenshots, and the browser bookmark all use, since
`grouper` publishes `8443:443` to the host. Keeping the tests on that same URL means
they validate the same entry point trainees use, not a container-networking
implementation detail. `network_mode: host` on `playwright` is what makes its own
`localhost` resolve to that published port, so the specs can stay a 1:1 match with
what a user would type into their browser.

Trade-off: `network_mode: host` only works this way on Linux Docker hosts. If you're
running this on Docker Desktop (Mac/Windows), you'd need to switch the tests to
`https://grouper/` and drop `network_mode: host`.

## Editing tests without rebuilding the image

`docker-compose.yml` bind-mounts the whole `runtime/` directory into the container at
`/tests/runtime` (also the container's working directory), so edits to
the `*-tests.ts` files or `playwright.config.ts` on the host take effect
immediately -- just re-run `docker compose exec playwright npx playwright test`, no
rebuild needed.

This mounts the *directory*, not the individual files, on purpose: a single-file bind
mount stays pinned to that file's original inode, and most editors (and tools like
`sed -i`) save by writing a new temp file and renaming it over the old one -- which
silently breaks a file-level mount until the container is recreated. Mounting the
parent directory avoids that; the container always sees whatever's currently at that
path.

You only need `docker compose build playwright` when `files/package.json` changes (a
new/updated dependency) -- that's the one thing that's still baked into the image.

Playwright's [codegen recorder](https://playwright.dev/docs/codegen) is the fastest
way to produce or update a test -- record against a running GTE at
`https://localhost:8443/`, then splice the generated steps into the relevant `test()`.

## Notes on the existing tests

- The lesson tests are grouped in a `test.describe.serial` block and log in once in
  a `beforeAll`, reusing the saved session (`storageState`) across both tests. They also
  mutate real server state (create folders/groups, import members), so they only pass
  against a **fresh** `grouper` container -- re-running them against a container that
  already has the `ref:student:students` group, for example, will fail on "Create new
  folder"/"Create new group". Recreate the container (`docker compose down && docker compose up -d`)
  between runs.

## Writing robust tests

Grouper's UI re-renders parts of a form via ajax, and several actions complete asynchronously, so:

- Typing into an autocomplete box is not enough; click the matching `option` before pressing Add,
  otherwise Grouper says "Select an entity from the search results".
- After a `selectOption`/`check` that re-renders the form, wait briefly before filling later fields,
  or the re-render can wipe them.
- Daemon jobs and the changelog populate groups, logs and mail after the click. Poll with
  `expect(async () => {...}).toPass()` (reload/Apply filter inside) rather than a single `expect`.
- Folder/group links in the tree have a leading Font Awesome glyph (e.g. `\uf07b`) in their accessible
  name that doesn't display in most editors/terminals. Copy such locators from codegen rather than retyping them.
- Each `test()` gets a fresh page, so start with a `page.goto()` even in a `describe.serial` block.
- Prefer `#leftMenuMiscellaneousLink` over the "Miscellaneous" link by name; the latter appears twice
  on the Miscellaneous page.
