# openGym in ONE container, for platforms that run a single process per app and give it a
# persistent volume: Fly.io first (fly.toml at the repository root), and anything with the same shape.
# The usual deployment is still docker-compose.yml with its two images; this one puts the same
# two pieces side by side: nginx serves the app and proxies /api to the API on 127.0.0.1, and
# start.sh runs both and stops the container when either one exits.
#
# Build from the repository root (the frontend imports api/coach/core, and nginx needs
# catalogue/media):
#
#   docker build -f contrib/fly/Dockerfile -t opengym-single .

# Same build stage as web/Dockerfile: see the comments there.
FROM --platform=$BUILDPLATFORM node:26-alpine AS build
WORKDIR /app/frontend
COPY frontend/package.json frontend/package-lock.json* ./
RUN npm ci --ignore-scripts
COPY api/coach/core/ /app/api/coach/core/
COPY frontend/ ./
ARG APP_BUILD=""
RUN APP_BUILD="$APP_BUILD" npm run build

FROM node:26-alpine
# nginx from Alpine instead of the nginx image, so Node comes from the same base as api/Dockerfile.
# gettext-envsubst renders web/nginx.conf.template, as the nginx image's entrypoint does.
RUN apk upgrade --no-cache \
 && apk add --no-cache nginx gettext-envsubst \
 && rm -f /etc/nginx/http.d/default.conf \
 && mkdir -p /run/nginx \
 && ln -sf /dev/stdout /var/log/nginx/access.log \
 && ln -sf /dev/stderr /var/log/nginx/error.log
# The user Coach jobs drop to (api/Dockerfile explains why it has to exist).
RUN adduser -D -H -s /sbin/nologin coach

WORKDIR /app/api
COPY api/package.json api/package-lock.json* ./
RUN npm ci --omit=dev --omit=optional && npm cache clean --force
# The whole api/ folder rather than api/Dockerfile's list of files, so a module added there
# cannot be missing here. node_modules stays out (.dockerignore).
COPY api/ ./

COPY web/nginx.conf.template /etc/nginx/opengym.conf.template
COPY web/05-check-base-path.sh /usr/local/bin/opengym-check-base-path
COPY contrib/fly/start.sh /usr/local/bin/opengym-start
# The default Content-Security-Policy is web/Dockerfile's, read from it here rather than copied,
# so it keeps the inline script's hash that src/lib/csp.test.js checks. The build stops if the
# line is not found. CONTENT_SECURITY_POLICY set at run time still replaces it (start.sh).
COPY web/Dockerfile /tmp/web.Dockerfile
RUN sed -i 's/\r$//' /usr/local/bin/opengym-check-base-path /usr/local/bin/opengym-start /tmp/web.Dockerfile \
 && chmod 755 /usr/local/bin/opengym-check-base-path /usr/local/bin/opengym-start \
 && sed -n 's/^ENV CONTENT_SECURITY_POLICY="\(.*\)"$/\1/p' /tmp/web.Dockerfile > /etc/nginx/opengym-csp \
 && test -s /etc/nginx/opengym-csp \
 && rm /tmp/web.Dockerfile
COPY --from=build /app/frontend/dist /usr/share/nginx/html
# The exercise stills and animations, 180 px, licensed from Gym visual for openGym only: see
# catalogue/media/NOTICE.md. Same files the web image ships.
COPY catalogue/media/ /usr/share/nginx/html/exercise-media/

ENV NODE_ENV=production
ENV DATA_DIR=/data
# nginx sits in front of the API and overwrites the forwarding headers, as in docker-compose.yml.
ENV TRUST_PROXY=1
# Where nginx finds the API. NGINX_PORT is left unset: start.sh takes it from the platform's PORT,
# or 8080 when there is none (Fly.io sets none; the root fly.toml's internal_port is 8080).
ENV API_PORT=3000
ENV BACKEND=127.0.0.1
# There is no DNS lookup to make (BACKEND is an address), but the template needs a resolver.
ENV RESOLVER=127.0.0.1
# No mcp container here, so /mcp answers its "not running" 503 straight away.
ENV MCP_BACKEND=127.0.0.1
ENV MCP_PORT=3100
ENV CF_CONNECTING_IP=""
ENV BASE_PATH=""
ENV MEDIA_UPLOAD_MAX=112m

EXPOSE 8080
CMD ["opengym-start"]
