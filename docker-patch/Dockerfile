FROM ghost:6.83.0

# Override Ghost's email templates. Paths verified in ghost:6.83.0; check them
# with `sh check.sh ghost:<version>` before changing the tag above.
# /var/lib/ghost/current is a symlink to /var/lib/ghost/versions/<version>.
#
# COPY adds files on top of the stock folder, so a folder you leave out keeps
# Ghost's defaults. Comment out any block you don't want.

# 1. Newsletter: bulk send when publishing a post with "Email to subscribers"
COPY templates/newsletter/ \
     /var/lib/ghost/current/core/server/services/email-service/email-templates/

# 2. System: password reset, staff invites, setup welcome, update notices
COPY templates/system/ \
     /var/lib/ghost/current/core/server/lib/mail/templates/

# 3. Staff notifications: signups, donations, milestones, paid cancellations, etc.
COPY templates/staff-notifications/ \
     /var/lib/ghost/current/core/server/services/staff/email-templates/

# 4. Shared email shell: newsletter base styles and the member welcome email wrapper
COPY templates/email-rendering/ \
     /var/lib/ghost/current/core/server/lib/email-rendering/partials/
