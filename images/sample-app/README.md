# sample-app Docker Image

The ZopDay onboarding sample: a one-page "Hello, &lt;name&gt;" site.

ZopDay's onboarding offers **Deploy a sample — a Hello World page with your
name on it**. The person types a name, the deploy passes it to this container
as `NAME`, and the page greets them with it. It is the first thing a new user
deploys, so the image is public, small, non-root, and ready in well under a
second.

> **amd64 only.** The `Image Deployment` workflow builds for the runner's
> architecture only, so the published image has no `linux/arm64` entry. The
> Dockerfile itself builds for both (see Build Image) if you need arm64.

The page follows the onboarding design's live sample page: a small
"Hello from ZopDay" line, a large "Hello, &lt;name&gt;" with the name in the
deploy orange, a "Deployed with ZopDay" line and one button. It is a single
self-contained HTML file — inline CSS, no web fonts, no CDN, no JavaScript —
dark by default and light when the visitor's OS is in light mode.

---

## Components & Versions

| Component                    | Version                | Description                                     |
|------------------------------|------------------------|-------------------------------------------------|
| nginxinc/nginx-unprivileged  | 1.30.6-alpine3.24-slim | Static server, runs as uid 101, listens on 8080 |

Bump `NGINX_VERSION` in the Dockerfile to pick up nginx or Alpine security
fixes.

---

## Contract

| Item       | Value                                                                                         |
|------------|-----------------------------------------------------------------------------------------------|
| `NAME`     | Name to greet. Whitespace trimmed and collapsed, cut to 40 characters, HTML-escaped. Empty or unset → `world`. |
| `APP_NAME` | Optional. Used only in the page title (`Hello, <name> · <app>`). Default `hello-world`.       |
| Port       | `8080` (declared with `EXPOSE`; ZopCloud reads it from there)                                |
| Probes     | `GET /healthz` → `200 ok`. Every other path → `200` with the page.                            |
| User       | `101` (non-root). Also runs under an arbitrary uid with group `0`.                            |

### How `NAME` is handled

`render-index.sh` runs at container start (from `/docker-entrypoint.d/`) and
writes `/usr/share/nginx/html/index.html` from `index.html.tmpl`. The value is
never passed to `eval`, a shell expansion or a `sed` replacement: `awk` reads
it from the environment, collapses whitespace and control characters, cuts it
to 40 characters on UTF-8 boundaries, replaces `& < > " ' { }` with HTML
entities, and splices it into the template with plain-text `index()`/`substr()`.
The page is written to a temporary file and moved into place, and the image
already contains a pre-rendered "Hello, world" page: if the page can't be
written at start (for example under `readOnlyRootFilesystem: true`), the
script logs one line and that page is served, instead of the container
exiting.

To keep the personalised page under a read-only root filesystem, mount a
writable `emptyDir` at `/usr/share/nginx/html` (and one at `/tmp`, which
nginx uses).

The server sends a strict `Content-Security-Policy` (inline styles only, no
scripts) and `Cache-Control: no-cache`, so a redeploy with a new name shows
up at once.

---

## Prerequisites

- Docker 20.10+ (Buildx only for a local multi-arch build)

---

## Build Image

From the repository root:

```bash
docker build -f images/sample-app/Dockerfile -t sample-app:latest images/
```

Multi-arch, locally (CI publishes amd64 only):

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -f images/sample-app/Dockerfile images/
```

---

## Verify

```bash
docker run -d --name sample-app -p 8080:8080 -e NAME=Asha sample-app:latest
curl -s localhost:8080/ | grep '<h1>'
#   <h1>Hello, <span>Asha</span></h1>
curl -s localhost:8080/healthz
# ok
docker rm -f sample-app
```

---

## Usage

```bash
docker run -p 8080:8080 -e NAME=Asha zopdev/sample-app:v0.0.1
```

Kubernetes:

```yaml
containers:
  - name: hello-world
    image: zopdev/sample-app:v0.0.1
    env:
      - name: NAME
        value: Asha
    ports:
      - containerPort: 8080
    readinessProbe:
      httpGet: { path: /healthz, port: 8080 }
```

---

## Publishing

Tag `sample-app-image-v<semver>` (for example `sample-app-image-v0.0.1`);
`.github/workflows/image-deployment.yaml` builds this Dockerfile with
`images/` as the context and pushes `zopdev/sample-app:v<semver>` and
`zopdev/sample-app:latest`.

---

## File Structure

```
images/sample-app/
├── Dockerfile          # nginx-unprivileged + config, template and render script
├── default.conf        # nginx server: :8080, /healthz, headers, every path → page
├── index.html.tmpl     # the page, with {{NAME}} and {{APP_NAME}} placeholders
├── render-index.sh     # start-up render: clean + escape NAME, write index.html
└── README.md
```

---

## Features

- Greets the deployer by name from one environment variable
- Safe by construction: escaped, length-capped, no `eval`, strict CSP
- Non-root, port 8080, `/healthz` for probes
- Pinned `-slim` base image; published for `linux/amd64`
- Self-contained page with dark and light themes, responsive down to phone width
