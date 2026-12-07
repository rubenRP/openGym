#!/bin/sh
# Runs the API and nginx in one container (contrib/fly/Dockerfile). Renders
# web/nginx.conf.template the way the nginx image's entrypoint does, starts both processes, and
# stops the container as soon as either one exits, so the platform restarts it instead of
# leaving a half-working app up.
set -eu

# The platform's PORT is the one nginx listens on (Railway and Render set it; Fly.io does not,
# so 8080, fly.toml's internal_port). The template and the API both call the API's port PORT,
# so PORT is the API's own from here on.
NGINX_PORT="${NGINX_PORT:-${PORT:-8080}}"
PORT="${API_PORT:-3000}"
if [ "$NGINX_PORT" = "$PORT" ]; then
  echo "$0: nginx and the API would both listen on $PORT. Set API_PORT to another port." >&2
  exit 1
fi
CONTENT_SECURITY_POLICY="${CONTENT_SECURITY_POLICY:-$(cat /etc/nginx/opengym-csp)}"
export NGINX_PORT PORT CONTENT_SECURITY_POLICY

# On Fly.io the app's own address, https://<app>.fly.dev, unless RP_ID and ORIGIN are set
# (your own domain). Fly sets FLY_APP_NAME on every Machine.
if [ -n "${FLY_APP_NAME:-}" ]; then
  RP_ID="${RP_ID:-$FLY_APP_NAME.fly.dev}"
  ORIGIN="${ORIGIN:-https://$FLY_APP_NAME.fly.dev}"
  export RP_ID ORIGIN
fi

opengym-check-base-path

# Only variables that are set are substituted, as in the nginx image: the template's own nginx
# variables ($api_upstream, $host...) are lowercase and stay as they are.
defined=$(printf '${%s} ' $(awk 'END { for (name in ENVIRON) { print ( name ~ /^[A-Za-z_][A-Za-z0-9_]*$/ ) ? name : "" } }' < /dev/null))
envsubst "$defined" < /etc/nginx/opengym.conf.template > /etc/nginx/http.d/opengym.conf
nginx -t -q

mkdir -p "$DATA_DIR"

node /app/api/server.js &
api=$!
nginx -g 'daemon off;' &
web=$!

set +e
stop() {
  kill -TERM "$api" "$web" 2>/dev/null
  wait
  exit 0
}
trap stop TERM INT

# BusyBox sh has no `wait -n`: check both every two seconds, sleeping in the background so a
# TERM is handled at once.
while kill -0 "$api" 2>/dev/null && kill -0 "$web" 2>/dev/null; do
  sleep 2 &
  wait $!
done
if kill -0 "$api" 2>/dev/null; then
  echo "$0: nginx exited, stopping the API too" >&2
else
  echo "$0: the API exited, stopping nginx too" >&2
fi
kill -TERM "$api" "$web" 2>/dev/null
wait
exit 1
