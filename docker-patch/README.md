# docker-patch

The override layer. See the [root README](../README.md) for the full picture: which email categories exist, what each one does, quick start, gotchas, and the version-upgrade workflow.

## Files

- `Dockerfile` — `FROM ghost:6.83.0` + four `COPY` blocks (one per folder, comment any out)
- `docker-compose.snippet.yml` — the four bind mounts in a minimal `ghost:` service
- `check.sh` — compares the folders with an image: run it after edits and before every image bump
- `templates/newsletter/` — bulk newsletter (post → subscribers)
- `templates/system/` — password resets, staff invites, setup welcome, update notices
- `templates/staff-notifications/` — staff alerts (signups, donations, milestones, etc.)
- `templates/email-rendering/` — shared email shell and CSS (newsletter + member welcome emails)

## Editing rule of thumb

| You want to… | Edit |
|---|---|
| Restyle the newsletter | `templates/newsletter/partials/styles.hbs` |
| Restructure the newsletter | `templates/newsletter/template.hbs` |
| Restyle staff notifications | `templates/staff-notifications/partials/styles.hbs` |
| Change a staff transactional email (e.g. password reset) | `templates/system/<name>.html` (inlined HTML, edit the styles directly) |
| Change the member welcome email layout | `templates/email-rendering/automated-email-wrapper.hbs` |

Member sign-in and sign-up emails are not here: they are built in code. See "Emails outside the four folders" in the root README.

## Selective overrides

Don't want to override all four? Comment out the corresponding mount (or `COPY` block). Ghost uses its built-in templates for any folder you don't override. A folder you do mount must contain every file the image has in it: run `sh check.sh ghost:6.83.0`.
