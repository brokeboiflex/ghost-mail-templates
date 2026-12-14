# ghost-mail-templates

Customize what Ghost's emails look like — **all of them**, not just the newsletter — without forking Ghost, without abandoning Mailgun, without losing native analytics or paywall handling.

This is a tiny **Docker patch**: your edited copies of Ghost's template folders, bind-mounted (or `COPY`'d) over the originals inside the official image. Ghost still renders and sends through its normal pipeline (Mailgun for bulk, configured SMTP for transactional) — only the HTML changes.

The templates here are stock copies from **`ghost:6.83.0`**. For older Ghost versions, use the git history: paths moved in 6.83.

## Why this exists

Ghost's admin panel (Settings → Newsletters) covers colors, fonts, and a few toggles for the newsletter only. Transactional emails (password resets, staff invites), staff notifications (signups, donations, milestones), and the member welcome email shell are entirely uneditable from the UI.

The official advice for editing those is "fork Ghost, modify, self-host." For a self-hoster running the official Docker image that's overkill: you only want to swap a handful of `.hbs` / `.html` files, not maintain a fork.

This repo is the minimal version of that: **four folders of templates you can edit, and a check script.**

## What gets overridden

`ghost:6.83.0` keeps these templates in four folders. Each is mirrored under `docker-patch/templates/`:

| Folder | What it covers | In-image destination (under `/var/lib/ghost/current/`) |
|---|---|---|
| `templates/newsletter/` | Bulk newsletter: `template.hbs`, CSS in `partials/styles.hbs`, feedback buttons, latest posts, paywall | `core/server/services/email-service/email-templates/` |
| `templates/system/` | Staff transactional: password reset, staff invites, the setup welcome email, update notices (`notification.html`) | `core/server/lib/mail/templates/` |
| `templates/staff-notifications/` | Staff alerts: new signup, donation, gift, milestone, paid started/cancelled, recommendation. Each `.hbs` has a plain-text `.txt.js` twin | `core/server/services/staff/email-templates/` |
| `templates/email-rendering/` | Shared shell: `email-wrapper.hbs` and the base CSS used by the newsletter and the member welcome emails; `automated-email-wrapper.hbs` is the welcome email layout | `core/server/lib/email-rendering/partials/` |

All files were copied from a running `ghost:6.83.0` container — they match what that image loads, byte-for-byte.

The newsletter and the welcome emails share one chain: `email-wrapper.hbs` includes the newsletter's `partials/styles.hbs`, which includes `base-styles.hbs`, `card-styles.hbs` and `content-styles.hbs`. A CSS change in `styles.hbs` therefore reaches both.

**A bind mount replaces the whole folder.** Ghost does not fall back to the image for a file missing from your copy: it fails when it loads it. Ghost also adds and changes files in these folders between versions (6.43 added `staff-notifications/types.js` and changed the `.txt.js` export, which crashed the staff emails of older copies). Run the check script after every edit and before every image bump:

```bash
sh docker-patch/check.sh ghost:6.83.0
```

It prints `MISSING` (file in the image, not in your copy), `EXTRA` (file Ghost never reads), `MOVED` (folder no longer at that path) and `CHANGED` (your edits, or stock files that are out of date).

## Emails outside the four folders

Ghost 6.83 builds these in code, not in template folders:

| Email | Where | How to change it |
|---|---|---|
| Member sign in, sign up, subscribe, email change | `core/server/services/members/emails/{signin,signup,signup-paid,subscribe,update-email}.js` | Wording via i18n (below); layout by bind-mounting a patched `.js` |
| Staff sign-in verification code | `core/server/auth/emails/signin.js` | Bind-mount a patched `.js` |
| Gift subscription emails | `core/server/services/gifts/email-templates/` | Wording via i18n; layout by bind-mounting patched files |
| Comment notifications | `core/server/services/comments/email-templates/` | Bind-mount patched files |

For these, mount single files (`./patched/signin.js:/var/lib/ghost/current/core/server/auth/emails/signin.js:ro`) rather than folders, so files Ghost adds next to them stay visible.

### Translating member emails (the common case)

Every visible string in the member and gift emails goes through Ghost's i18n `t()` helper. Ghost picks the locale from the site language (Settings → General). For a Polish site it loads `pl/ghost.json`; any key whose value is `""` falls back to English — which is why a non-English site often gets **half-translated** emails: upstream simply hasn't filled in the newer keys.

Fix by completing the locale file and bind-mounting it over the image's copy:

```yaml
- ./i18n/locales/pl/ghost.json:/var/lib/ghost/current/node_modules/@tryghost/i18n/locales/pl/ghost.json:ro
```

Steps:

1. Pull the locale that ships with your exact version (keys change between releases):
   ```bash
   docker run --rm ghost:6.83.0 cat /var/lib/ghost/current/node_modules/@tryghost/i18n/locales/pl/ghost.json > pl-ghost.json
   ```
2. Fill every `""` value with a translation. Preserve placeholders (`{siteTitle}`, `{otc}`, `{email}`, …), the `%%{...}%%` markers, the `_one/_few/_many/_other` plural suffixes, and any inline HTML.
3. Place the result at `i18n/locales/<lang>/ghost.json` and add the bind-mount above.
4. On a version bump, pull the new file again, keep your values, and translate any keys upstream added.

To find which strings a given email uses, grep the module: `grep -oE "t\('[^']+'" core/server/services/members/emails/signin.js`.

### Restyling member emails (rarely needed)

If you must change the layout or colors (not just wording), bind-mount the patched module, e.g. `./members-emails/signin.js:/var/lib/ghost/current/core/server/services/members/emails/signin.js:ro`. **Caveat:** this is version-specific application code, not a stable template — re-apply your change to the new stock file on every Ghost upgrade, since a changed signature or import will break the email (or boot).

## Repo layout

```
ghost-mail-templates/
├── README.md                              ← you are here
└── docker-patch/
    ├── Dockerfile                         FROM ghost:6.83.0 + 4 COPY blocks (any are optional)
    ├── docker-compose.snippet.yml         the four bind mounts in a minimal ghost service
    ├── check.sh                           compares the folders with an image
    └── templates/
        ├── newsletter/
        │   ├── template.hbs
        │   └── partials/{feedback-button,latest-posts,paywall,styles}.hbs
        ├── system/
        │   ├── invite-user.html
        │   ├── invite-user-by-api-key.html
        │   ├── reset-password.html
        │   ├── welcome.html               (sent when the site is set up)
        │   ├── notification.html          (update and security notices to staff)
        │   ├── test.html                  (no route sends it in 6.83)
        │   └── raw/                       un-inlined sources
        ├── staff-notifications/
        │   ├── new-free-signup.hbs            (+ .txt.js plain-text twin for each)
        │   ├── new-paid-started.hbs
        │   ├── new-paid-cancellation.hbs
        │   ├── donation.hbs
        │   ├── gift.hbs
        │   ├── new-gift-subscription.hbs
        │   ├── new-milestone-received.hbs
        │   ├── recommendation-received.hbs
        │   ├── types.js
        │   └── partials/{preview,styles}.hbs
        └── email-rendering/
            ├── email-wrapper.hbs              shared outer shell
            ├── automated-email-wrapper.hbs    member welcome email layout
            └── {base,card,content}-styles.hbs shared CSS
```

## Quick start

### 1. Vendor this folder into your deploy repo

Drop `ghost-mail-templates/` next to your `docker-compose.yml` (or anywhere reachable by a relative path).

### 2. Add bind-mounts to your `ghost:` service (recommended)

Pin the image to the version the templates came from and overlay the four folders as read-only volumes. No image build, no Dockerfile needed.

```diff
 services:
   ghost:
-    image: ghost:6
+    image: ghost:6.83.0
     restart: always
     volumes:
       - ghost:/var/lib/ghost/content
+      - ./ghost-mail-templates/docker-patch/templates/newsletter:/var/lib/ghost/current/core/server/services/email-service/email-templates:ro
+      - ./ghost-mail-templates/docker-patch/templates/system:/var/lib/ghost/current/core/server/lib/mail/templates:ro
+      - ./ghost-mail-templates/docker-patch/templates/staff-notifications:/var/lib/ghost/current/core/server/services/staff/email-templates:ro
+      - ./ghost-mail-templates/docker-patch/templates/email-rendering:/var/lib/ghost/current/core/server/lib/email-rendering/partials:ro
```

Comment out any of the four lines to keep Ghost's defaults for that category. Mailgun env vars, MySQL, Traefik labels, Tinybird analytics — untouched. Ghost's runtime is identical; only the HTML it generates is different.

Don't use a floating tag such as `ghost:6` with folder mounts: a pull can move to a version whose folders differ from your copies.

A minimal example is at [`docker-patch/docker-compose.snippet.yml`](docker-patch/docker-compose.snippet.yml).

### 2b. Alternative: build a custom image

If you'd rather ship a self-contained image (e.g. push to a registry, run on multiple hosts without sharing the templates folder), use the Dockerfile instead:

```diff
 services:
   ghost:
-    image: ghost:6.83.0
+    build:
+      context: ./ghost-mail-templates/docker-patch
```

The Dockerfile `COPY`s the folders on top of the stock ones, so unlike a bind mount it doesn't hide files Ghost adds. For Dokploy with git-based deploys, the bind-mount approach is simpler and faster.

### 3. Edit only what you want to change

For pure visual changes:

- **Newsletter and welcome email look** → `templates/newsletter/partials/styles.hbs` (and the shared CSS in `templates/email-rendering/`)
- **Staff notifications look** → `templates/staff-notifications/partials/styles.hbs`
- **Staff transactional look** → those are inlined HTML; edit the `<style>` blocks and inline styles directly inside each `.html` file

For structural changes, edit the corresponding `.hbs` / `.html`. Then run `sh docker-patch/check.sh ghost:6.83.0`.

### 4. Restart and test

```bash
docker compose up -d --force-recreate ghost    # or: docker compose up -d --build ghost
```

How to trigger each email:
- **Newsletter**: Settings → Newsletters → send a test email of a post
- **Staff transactional**: invite a staff user (invite), "Forgot?" on the sign-in screen (reset password)
- **Staff notifications**: Settings → Staff → your user → email notifications on, then trigger the event (e.g. sign up a test member to fire `new-free-signup`)
- **Member welcome**: enable a welcome email (Settings → Memberships) and sign up a test member

Point the SMTP settings at a local catcher such as Mailpit to see every email without sending real mail.

## What's safe to edit

| Edit freely | Preserve as-is |
|---|---|
| Anything inside `<style>` blocks | `{{{html}}}` in `newsletter/template.hbs` and `{{{content}}}` in `email-rendering/automated-email-wrapper.hbs` (the email body — removing it produces empty emails) |
| Wrapper layout, section order, copy text | The `%%{unsubscribe_url}%%` and `%%{manage_account_url}%%` markers in the newsletter and `{{unsubscribeUrl}}` in welcome emails (legally required) |
| The "Powered by Ghost" footer block | The other `%%{...}%%` markers: Ghost replaces them per recipient after rendering |
| `latest-posts.hbs` markup and styling | The hidden preheader span (controls inbox preview text) |
| `feedback-button.hbs` (or remove the partial entirely) | `{{resetUrl}}` (reset password) and `{{resetLink}}` (invites) in `system/` templates — these ARE the email |
| Staff notification copy and layout | `<table>`-based layout primitives — email clients require them |

## CSS gotchas (email rendering)

Email is not the modern web. Keep this in mind:

- No `flex`, `grid`, or CSS variables in production. Outlook/desktop clients silently drop them.
- Use `<table>` for layout, not `<div>` floats.
- Inline-friendly properties only. Ghost's renderer inlines styles automatically — but unsupported rules get inlined too, then ignored.
- Test in Litmus / Email on Acid before celebrating, or at minimum: Gmail web, Gmail iOS, Apple Mail, Outlook.
- `@media (prefers-color-scheme: dark)` works in some clients but Gmail strips it; design dark-mode-friendly defaults instead of relying on it.

## On the `system/raw/` directory

`templates/system/` contains pre-inlined HTML that Ghost loads at runtime. The `raw/` subdirectory is the un-inlined source that Ghost's build tooling uses to *generate* the inlined versions. **You only need to edit the inlined files** (the ones at the top level of `system/`) — the `raw/` files are there for completeness but aren't loaded by Ghost in this build path. If you want to use the raw source as your editing format, you'll need to inline the CSS yourself before placing the result in `templates/system/<name>.html`. For most edits, edit the inlined version directly.

## Maintenance: Ghost version upgrades

Before bumping the image tag:

```bash
sh docker-patch/check.sh ghost:NEW
```

- `MOVED`: Ghost keeps that folder elsewhere now. Find the new path (`docker run --rm ghost:NEW find /var/lib/ghost/current/core -name '<a file from the folder>'`), then update the Dockerfile, your compose mounts, and `check.sh`.
- `MISSING`: copy the file in from the image (`docker cp`). Until you do, Ghost fails when it loads it.
- `EXTRA`: the file moved or was renamed; Ghost no longer reads it. Move your edits to the new file.
- `CHANGED`: three-way merge your edit onto the new stock file. Get the old and new stock folders from both images (`docker create` + `docker cp`, as `check.sh` does), then for each changed file:
  ```bash
  git merge-file docker-patch/templates/<file> /tmp/old/<file> /tmp/new/<file>
  ```
  A file you never edited can simply be replaced with the new stock copy.

Re-run `check.sh` until it prints `OK`, then test every email (see Quick start, step 4) before deploying.

## Known limits

- **Mailgun's wrapping** (open-tracking pixel, click-rewriting) is added server-side by Mailgun *after* Ghost hands over the rendered HTML. Disable per-domain in your Mailgun dashboard if unwanted.
- **Subject lines and preview text** for newsletters come from the post itself in Ghost admin (post settings → Email → Subject), not from these templates.
- **Email body content of welcome emails** is written in Ghost admin; only the layout around it lives in `email-rendering/automated-email-wrapper.hbs`.
- Ghost may add new email types in future versions (6.83 added gift emails and `system/notification.html`). If a new folder appears, add it to the Dockerfile, the compose mounts and `check.sh`.

## Why not other approaches?

- **Theme `newsletter.hbs` file**: Ghost themes can't override email templates. The newsletter render path doesn't consult the active theme.
- **Mailgun template editing**: Mailgun's template feature only applies if a sender uses its template API. Ghost sends pre-rendered HTML, so dashboard templates are bypassed.
- **Webhook-based replacement** (e.g. Ghosler): works, but disables Ghost's native send and you reimplement open tracking, paywall logic, unsubscribe handling, and admin analytics. Use it only if you need behavior Ghost won't do — not for restyling.
- **Forking Ghost**: same end result as this patch, but you maintain a fork forever. This Dockerfile is the lazy, correct version.

## Sources

- [Ghost newsletter templates — TryGhost/Ghost](https://github.com/TryGhost/Ghost/tree/main/ghost/core/core/server/services/email-service/email-templates)
- [Ghost staff transactional templates — TryGhost/Ghost](https://github.com/TryGhost/Ghost/tree/main/ghost/core/core/server/lib/mail/templates)
- [Ghost staff notification templates — TryGhost/Ghost](https://github.com/TryGhost/Ghost/tree/main/ghost/core/core/server/services/staff/email-templates)
- [Ghost shared email partials — TryGhost/Ghost](https://github.com/TryGhost/Ghost/tree/main/ghost/core/core/server/lib/email-rendering/partials)
- [Official Ghost Docker image — docker-library/ghost](https://github.com/docker-library/ghost)
- [Ghost newsletter design settings — official docs](https://ghost.org/help/email-design/)

## License

Template files in `docker-patch/templates/` are copies of Ghost's templates and remain under Ghost's MIT license. Everything else in this repo is MIT.
