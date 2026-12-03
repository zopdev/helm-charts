# -------------------------------
# ZopDay sample app ("Hello, <name>")
# -------------------------------
# WHY THIS IMAGE EXISTS:
# ZopDay's onboarding offers "Deploy a sample — a Hello World page with your
# name on it". The person types a name, the deploy passes it as the NAME
# environment variable, and this container serves a page that says
# "Hello, <name>". It is the first thing a new user deploys, so it must be
# public, small and start in well under a second.
#
# The page matches the onboarding design's live sample page (the Ship
# preview: "Hello from ZopDay", a large "Hello, <name>" with the name in the
# deploy orange, and one small line).
#
# ENV CONTRACT:
#   NAME      the name to greet. Trimmed, cut to 40 characters and
#             HTML-escaped. Empty or unset -> "world".
#   APP_NAME  optional, used only in the page title. Default "hello-world".
#   Port      8080 (EXPOSEd below - ZopCloud reads EXPOSE for the port).
#   Probes    GET /healthz -> 200 "ok". GET / -> 200 as well.


# -------------------------------
# Version pinning
# -------------------------------
# nginx-unprivileged: the official nginx build that runs as a non-root user
# (uid 101) and listens on 8080. Pinned to the stable branch on a fixed Alpine
# release so a rebuild is reproducible; bump it here to pick up nginx or Alpine
# security fixes. The -slim variant leaves out libraries this page never loads
# (libxml2, libxslt, curl, expat, brotli), with their CVEs.
#
# The image is published for amd64 only: the Image Deployment workflow builds
# for the runner's architecture.
ARG NGINX_VERSION=1.30.6-alpine3.24-slim


# -------------------------------
# Final image
# -------------------------------
FROM nginxinc/nginx-unprivileged:${NGINX_VERSION}

# The base image ends as the nginx user; the copies below need root.
USER root

COPY sample-app/default.conf /etc/nginx/conf.d/default.conf
COPY sample-app/index.html.tmpl /usr/share/sample-app/index.html.tmpl
COPY sample-app/render-index.sh /docker-entrypoint.d/40-render-index.sh

# Render the default "Hello, world" page now, so the image still serves a
# page if the start-up render ever fails. Then let the runtime user (and
# group 0, for platforms that run as an arbitrary uid) rewrite it.
RUN chmod 0755 /docker-entrypoint.d/40-render-index.sh \
 && /docker-entrypoint.d/40-render-index.sh \
 && rm -f /usr/share/nginx/html/50x.html \
 && chown -R 101:0 /usr/share/nginx/html \
 && chmod -R g+w /usr/share/nginx/html \
 && grep -q 'Hello, <span>world</span>' /usr/share/nginx/html/index.html

USER 101

EXPOSE 8080
