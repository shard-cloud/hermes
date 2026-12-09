#!/bin/sh
set -e

# Hermes Agent v0.23.6, pinned by commit. PyPI stops at 0.19.0 and ships no
# browser UI, so this installs from the official installer instead.
HERMES_COMMIT=a6d60eda2aa6d0bf59189a79647ca8e35600a141

# Everything Hermes keeps (config, API keys, memory, skills, sessions, and its
# own Python and Node) lives under $HOME. On the Python runtime that is /app,
# the persistent volume, so a restart does not reinstall.
export HOME=/app
export HERMES_HOME=/app/.hermes
export PATH="/app/.local/bin:$PATH"

# The runtime image points PYTHONPATH at /app/.lib for pip --target installs.
# Hermes runs its own Python and needs none of it.
unset PYTHONPATH

# The runtime image sets DISPLAY=:99 but runs no X server. With it set, Hermes
# opens sign-in links (connecting Claude, for one) in the image's Chrome, which
# refuses to start as root ("Running as root without --no-sandbox is not
# supported"). Without it Hermes only prints the link, as it does anyway.
unset DISPLAY

INSTALL_DIR="$HERMES_HOME/hermes-agent"

# The browser UI is only served behind a sign-in, and the gateway refuses to
# open it on a public address without one. Stop here with a clear message
# instead of installing everything and then serving nothing.
#
# Hermes strips whitespace from these values and treats a blank one as unset,
# and a sign-in it cannot build is dropped without a word: the gateway then
# only says "no auth providers are registered" and nothing listens on port 80.
# So check them the way Hermes reads them.
strip() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

if [ -z "$(strip "$HERMES_DASHBOARD_BASIC_AUTH_USERNAME")" ] || [ -z "$(strip "$HERMES_DASHBOARD_BASIC_AUTH_PASSWORD")" ]; then
  echo "HERMES_DASHBOARD_BASIC_AUTH_USERNAME and HERMES_DASHBOARD_BASIC_AUTH_PASSWORD must be set and not blank: they are the sign-in for the web UI." >&2
  exit 1
fi

# The secret that signs the sign-in sessions needs at least 16 characters, and
# with a shorter one Hermes drops the whole sign-in (the same silent failure).
# Unset, it makes a random one at every start: the sign-in works and the
# logins only end when the app restarts.
secret=$(strip "$HERMES_DASHBOARD_BASIC_AUTH_SECRET")
if [ -n "$secret" ] && [ "${#secret}" -lt 16 ]; then
  echo "HERMES_DASHBOARD_BASIC_AUTH_SECRET has fewer than 16 characters, so it is ignored and logins end whenever the app restarts. Use a longer one, such as the output of 'openssl rand -base64 32'." >&2
  unset HERMES_DASHBOARD_BASIC_AUTH_SECRET
fi

# The browser UI (Hermes calls it the Webapp) is a prebuilt bundle shipped
# with this template. Building it needs between 2 and 3 GB of RAM (at 2 GB it
# is OOM-killed), and this app only gets 2 GB. webapp-dist.tar.gz is the
# dist-webapp folder from `hermes webapp --build-only` at the commit above,
# built on a larger machine; rebuild it whenever HERMES_COMMIT changes.
# HERMES_WEBAPP_DIST makes Hermes serve it as it is instead of building its own.
# It is unpacked before the install below on purpose: the installer rebuilds
# the Webapp whenever webapp.enabled is already set (any reinstall over an
# existing volume) unless it finds this bundle, and that build is OOM-killed.
#
# The app runs as root without CAP_DAC_OVERRIDE, so root can't delete files
# in a folder it doesn't own. tar run as root keeps the archive's owner (the
# uid of the machine that packed it) unless told not to, and the next start's
# rm then fails with "Permission denied" and the app crash-loops. The chown
# repairs volumes already unpacked that way (CAP_CHOWN is kept).
export HERMES_WEBAPP_DIST=/app/webapp-dist
if [ -d "$HERMES_WEBAPP_DIST" ]; then
  chown -R "$(id -u):$(id -g)" "$HERMES_WEBAPP_DIST"
fi
rm -rf "$HERMES_WEBAPP_DIST"
mkdir -p "$HERMES_WEBAPP_DIST"
tar --no-same-owner -xzf /app/webapp-dist.tar.gz -C "$HERMES_WEBAPP_DIST"

# Install on the first start, and again when this file pins another commit
# (the browser UI above must match the installed version). The marker is
# written last, so an interrupted install is retried on the next start.
if [ "$(cat "$HERMES_HOME/.template-commit" 2>/dev/null)" != "$HERMES_COMMIT" ]; then
  # No marker at all means the first install never finished (this template has
  # always written it), so the checkout is half-made. Rerun over it, the
  # installer tries to `git stash` its changes and can stop there ("could not
  # stash local changes"). It holds only code and Hermes's own Python and Node;
  # the user's config, keys and data are elsewhere in $HERMES_HOME, so start it
  # over. chown first: root can't delete what it doesn't own (see above).
  if [ ! -f "$HERMES_HOME/.template-commit" ] && [ -d "$INSTALL_DIR" ]; then
    chown -R "$(id -u):$(id -g)" "$INSTALL_DIR"
    rm -rf "$INSTALL_DIR"
  fi
  curl -fsSL "https://raw.githubusercontent.com/NousResearch/hermes-agent/$HERMES_COMMIT/scripts/install.sh" \
    -o /tmp/hermes-install.sh
  # No browser or computer-use driver: large, and not usable in this container.
  # The installer also builds Hermes's own dashboard (its "web UI"), which with
  # the default settings peaks near 1.8 GB of RAM and, on top of the rest, gets
  # the app OOM-killed at 2 GB. A 768 MB Node heap (512 MB fails) and one build
  # thread bring it to about 1.1 GB; they apply to this command only.
  NODE_OPTIONS=--max-old-space-size=768 RAYON_NUM_THREADS=1 \
  bash /tmp/hermes-install.sh --non-interactive --skip-browser --skip-computer-use \
    --commit "$HERMES_COMMIT" --dir "$INSTALL_DIR" --hermes-home "$HERMES_HOME"
  echo "$HERMES_COMMIT" > "$HERMES_HOME/.template-commit"
fi

# Claude Code CLI (`claude`), so `claude -p "..."` works in the app terminal and
# Hermes's claude-code skill finds it. Installed once into /app/.local with the
# runtime image's Node (about 410 MB on the volume; npm's own cache goes to /tmp
# so it does not add another 190 MB). Pinned to the version tested with this
# template; reinstalled only when missing or broken, so update it by hand with
# `npm install -g --prefix /app/.local @anthropic-ai/claude-code@<version>`.
# The app does not depend on it, so a failed install only prints a warning.
CLAUDE_CLI_VERSION=2.1.337
if ! "$HOME/.local/bin/claude" --version >/dev/null 2>&1; then
  npm install -g --prefix "$HOME/.local" --cache /tmp/claude-npm-cache --no-fund --no-audit \
    "@anthropic-ai/claude-code@$CLAUDE_CLI_VERSION" \
    || echo "Could not install the Claude Code CLI; the app works without it." >&2
  rm -rf /tmp/claude-npm-cache
fi

# The platform terminal runs each command as `/bin/sh -c` with the container's
# own PATH, which has no /app/.local/bin and never reads the .bashrc/.profile
# the installer edited, so a plain `hermes` or `claude` is "not found" there.
# /usr/local/bin is already on that PATH but is not on the volume, so put them
# there on every start. Not as links: the terminal also keeps the image's
# DISPLAY, so the small script drops it the way the `unset DISPLAY` above does
# for the gateway (or `hermes auth add anthropic` opens Chrome, which refuses
# to run as root). rm first: writing through an old link would overwrite the
# real program.
for tool in hermes claude; do
  [ -e "$HOME/.local/bin/$tool" ] || continue
  { rm -f "/usr/local/bin/$tool" \
    && printf '#!/bin/sh\nunset DISPLAY\nexec %s "$@"\n' "$HOME/.local/bin/$tool" > "/usr/local/bin/$tool" \
    && chmod 755 "/usr/local/bin/$tool"; } 2>/dev/null \
    || echo "Could not add $tool to /usr/local/bin; in the terminal use /app/.local/bin/$tool." >&2
done

# The gateway serves the browser UI on its own listener. Only 0.0.0.0:80 is
# routed to the app, and that address needs the sign-in above. Idempotent, so
# safe to run on every start.
hermes config set webapp.enabled true
hermes config set webapp.host 0.0.0.0
hermes config set webapp.port 80

# Behind the reverse proxy it only believes X-Forwarded-Proto/-For from
# addresses it was told to trust. Private/CGNAT ranges cover common proxy
# placements without needing the exact proxy IP.
hermes config set dashboard.trusted_proxies \
  '["10.0.0.0/8","172.16.0.0/12","192.168.0.0/16","100.64.0.0/10"]'

# PUBLIC_ORIGIN is resolved from the {DOMAIN} placeholder at deploy time (see
# the app's env vars) to this app's public URL. The browser UI builds its
# sign-in links from it.
if [ -n "$PUBLIC_ORIGIN" ]; then
  hermes config set webapp.public_url "$PUBLIC_ORIGIN"
fi

# --external-supervisor: the platform restarts the container when this exits,
# so /restart and /update inside Hermes exit back to it instead of spawning a
# detached replacement that would die with the container.
exec hermes gateway run --external-supervisor
