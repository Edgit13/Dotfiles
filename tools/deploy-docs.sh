#!/usr/bin/env bash
#
# tools/deploy-docs.sh — publish the static site to the docs server.
#
#   ./tools/deploy-docs.sh
#   EDOTS_DOCS_HOST=user@host EDOTS_DOCS_DIR=/srv/edots ./tools/deploy-docs.sh
#
# The target can also live in ~/.config/edots/deploy.env (chmod 600) as
# EDOTS_DOCS_HOST and EDOTS_DOCS_DIR, so machine-specific hosts stay out of git.
# rsync only. No credentials are stored here: ssh either uses your key or asks
# for the password interactively. The server publishes the directory with nginx
# (tools/nginx/edots-site.conf) and Cloudflare Tunnel (tools/cloudflared/), so a
# deploy needs no restart and no open inbound port.
#
# Cloudflare keeps assets at the edge, so an rsync alone can leave an old
# style.css or app.js in front of fresh HTML. The script stages a copy and adds
# ?v=<content-hash> to every local asset URL (tools/version-docs.py), so a
# changed file always gets a new URL. Set both variables below and the script
# also purges the zone after copying:
#
#   EDOTS_CF_ZONE=<zone-id> EDOTS_CF_TOKEN=<api-token> ./tools/deploy-docs.sh
#
# The same two variables may live in ~/.config/edots/cloudflare.env (chmod 600)
# instead of the shell history. The token never enters the repository.
#
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
DEPLOY_ENV="${EDOTS_DEPLOY_ENV:-${XDG_CONFIG_HOME:-$HOME/.config}/edots/deploy.env}"
if [ -f "$DEPLOY_ENV" ]; then
    # shellcheck disable=SC1090
    . "$DEPLOY_ENV"
fi
HOST="${EDOTS_DOCS_HOST:-}"
DIR="${EDOTS_DOCS_DIR:-}"

# Credentials live outside the repo. Sourcing them keeps the token out of the
# shell history; both the EDOTS_ and the plain Cloudflare names are accepted.
CF_ENV="${EDOTS_CF_ENV:-${XDG_CONFIG_HOME:-$HOME/.config}/edots/cloudflare.env}"
if [ -f "$CF_ENV" ]; then
    # shellcheck disable=SC1090
    . "$CF_ENV"
fi
CF_ZONE="${EDOTS_CF_ZONE:-${CLOUDFLARE_ZONE_ID:-}}"
CF_TOKEN="${EDOTS_CF_TOKEN:-${CLOUDFLARE_API_TOKEN:-}}"

info() { printf '\033[35m::\033[0m  %s\n' "$*"; }
warn() { printf '\033[33m!!\033[0m  %s\n' "$*" >&2; }
die()  { printf '\033[31merr\033[0m  %s\n' "$*" >&2; exit 1; }

purge_cloudflare() {
    if [ -z "$CF_ZONE" ] && [ -z "$CF_TOKEN" ]; then
        info "Cloudflare purge skipped — set EDOTS_CF_ZONE and EDOTS_CF_TOKEN"
        return 0
    fi
    if [ -z "$CF_ZONE" ] || [ -z "$CF_TOKEN" ]; then
        warn "Cloudflare purge needs both EDOTS_CF_ZONE and EDOTS_CF_TOKEN"
        return 0
    fi
    command -v curl >/dev/null 2>&1 || { warn "curl is not installed — purge skipped"; return 0; }

    info "purging Cloudflare cache for zone $CF_ZONE"
    local response
    # The token goes through curl's config on stdin, never through argv, so it
    # cannot show up in `ps` or a shell trace.
    if ! response="$(printf 'header = "Authorization: Bearer %s"\n' "$CF_TOKEN" \
        | curl -fsS --max-time 20 -K - -X POST \
            "https://api.cloudflare.com/client/v4/zones/$CF_ZONE/purge_cache" \
            -H "Content-Type: application/json" \
            --data '{"purge_everything":true}')"; then
        warn "Cloudflare purge failed — purge from the dashboard, then hard-reload"
        return 0
    fi
    if printf '%s' "$response" | grep -Eq '"success"[[:space:]]*:[[:space:]]*true'; then
        info "Cloudflare cache purged"
    else
        warn "Cloudflare did not confirm the purge — check the zone and token"
    fi
}

[ -n "$HOST" ] || die "set EDOTS_DOCS_HOST (or EDOTS_DOCS_HOST in $DEPLOY_ENV)"
[ -n "$DIR" ] || die "set EDOTS_DOCS_DIR (or EDOTS_DOCS_DIR in $DEPLOY_ENV)"
command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
[ -d "$REPO_DIR/docs" ] || die "docs/ not found"

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/edots-docs.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
cp -a "$REPO_DIR/docs/." "$STAGE/"
if command -v python3 >/dev/null 2>&1; then
    python3 "$REPO_DIR/tools/version-docs.py" "$STAGE"
else
    warn "python3 is not installed — deploying without cache-busting"
fi

info "deploying docs/ to $HOST:$DIR"
rsync -az --delete --itemize-changes \
    -e "ssh -o ConnectTimeout=8" \
    "$STAGE/" "$HOST:$DIR/"

purge_cloudflare

info "done — https://ekhub.pp.ua/"
