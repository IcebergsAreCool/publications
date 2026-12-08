# 22 — Build and ship

!!! abstract "In short"
    - Every commit to the main branch produces one version: a container
      image of the backend and a build of the frontend. The same version
      moves through all environments; only the configuration differs.
    - Jib builds the backend's image without a Docker daemon, on the
      company's approved Java base image. The helpdesk runs on the JVM;
      a native image would buy little for a service that runs all day.
    - The frontend is uploaded to the storage bucket for static content:
      hashed files first, cached for a year; `index.html` last, never
      cached.
    - Dev Services start everything for development and tests. Docker
      Compose runs the whole system with the frontend.
    - A pipeline builds, tests, checks the contracts and the
      infrastructure code, and hands each release to GitOps.

## The problem: from a commit to a release

A developer merges a change on Tuesday afternoon. By Wednesday, it should
run in production, without anyone building something on their laptop,
copying files, or remembering a step. The same change must reach the test
environment first, in exactly the form that will later reach production.
And if something goes wrong, the previous version must be back within
minutes.

This chapter builds the path from a commit to a release: what is built,
how it is built, where it goes, and what is checked on the way. Deploying
it into Kubernetes is the topic of [Chapter 23](23-running-on-kubernetes.md).

## What this chapter builds

| Path under `code/` | What it holds |
| --- | --- |
| `backend/app/src/main/resources/application.properties` | The image settings |
| `frontend/scripts/upload.sh` | The upload of the frontend to its bucket |
| `deploy/compose/` | Docker Compose for running the whole system locally, with the versions in `.env` |
| `backend/scripts/check-migrations.sh` | The check of the new migrations against the last release and its sample data |
| `.github/workflows/helpdesk.yml` (at the repository root) | The pipeline |
| `.github/workflows/helpdesk-evaluation.yml` (at the repository root) | The nightly evaluation of the triage model |
| `.github/renovate.json` (at the repository root) | Which updates Renovate proposes |

## One version, everywhere

Every commit to the main branch gets a version, such as `1.9.0-42-g3f9a2c1`:
the last release tag, the number of commits since, and the commit. The
backend image is tagged with it, the frontend build carries it, and the
Grafana dashboards show it. When a support agent reports a problem, the
version in the browser's telemetry says which commit they were using.

The same image and the same frontend build move from the test environment
to production. Nothing is built again for production, because a second
build is a second chance for a difference. Everything that differs between
environments, such as addresses, credentials, and the number of instances,
is configuration ([Chapter 09](09-running-in-the-cloud.md)).

## The backend image

The extension `quarkus-container-image-jib` builds the image as part of the
Maven build. Jib does not need a Docker daemon, which makes it simple to run
in a pipeline, and it puts the dependencies, the application's own classes,
and the resources into separate layers. A release that changes only the
helpdesk's code therefore uploads a few hundred kilobytes, not the whole
image.

```properties
quarkus.container-image.registry=registry.example.com
quarkus.container-image.group=helpdesk
quarkus.container-image.name=helpdesk
quarkus.jib.base-jvm-image=registry.example.com/base/java-25-runtime:25
quarkus.jib.user=185
```

The base image comes from the company's registry, not from the internet.
The platform team maintains it, scans it, and updates it with security
fixes. The helpdesk names it by its Java release, and Renovate adds the
digest of the image that the platform team approved, so that a build
always uses exactly that image. When a new one is published, Renovate
proposes the new digest as a pull request ([Chapter 24](24-evolving.md)).
The image runs the application as the user with the ID 185, never as root.

The pipeline builds and pushes the image with one command. The tests ran in
an earlier job of the same pipeline, so this build skips them:

```console
$ ./mvnw -B package -pl app -am -DskipTests \
    -Dquarkus.application.version="$VERSION" \
    -Dquarkus.container-image.build=true \
    -Dquarkus.container-image.push=true \
    -Dquarkus.container-image.tag="$VERSION"
```

The version goes into the image twice: as its tag, and as the
application's version. Quarkus fixes the application's version when it
builds, and adds it to every trace, metric, and log entry as
`service.version`, so a dashboard can compare the old and the new release
during a rollout.

Where the company's registry cannot be reached, such as on a developer's
laptop or in the jobs that only test the image, the property
`quarkus.jib.base-jvm-image` names the public `eclipse-temurin:25-jre`
instead. Such an image never leaves the machine that built it.

## JVM or native image

Quarkus can also compile the application ahead of time into a native
executable with GraalVM or Mandrel. The choice is a trade-off:

| | JVM | Native image |
| --- | --- | --- |
| Startup | A few seconds | Well under a second |
| Memory | More | Less |
| Throughput under constant load | Higher, thanks to the JIT compiler | Lower |
| Build time | About a minute | Several minutes, with a lot of memory |
| Libraries | Everything works | Some need extra configuration for reflection |
| Diagnosis | The usual JVM tools: thread dumps, heap dumps, profilers | Fewer tools |

The helpdesk runs all day, with at least two instances, and handles a
steady load. A few seconds of startup do not matter, and throughput and
diagnosis do. It therefore runs on the JVM. A native image is the better
choice for applications that start often and run briefly, such as
functions that scale to zero, command-line tools, or many small services
on a crowded cluster.

Java 25 also narrows the gap from the JVM side. Its ahead-of-time cache
from Project Leyden stores classes that were loaded and linked in a
training run, and makes later starts faster without giving up the JIT
compiler. Whether the cache pays off for the helpdesk is worth measuring,
not assuming.

## The frontend build

The frontend build from [Chapter 18](18-react-frontend.md) is a folder of
files. The pipeline uploads it to the bucket for static content, which the
storage team provides, and the API gateway serves it
([Chapter 23](23-running-on-kubernetes.md)). The upload script sets the
caching rules, and its order matters:

```bash
#!/usr/bin/env bash
set -euo pipefail

: "${STATIC_BUCKET:?Set STATIC_BUCKET, such as helpdesk-static}"
: "${S3_ENDPOINT:?Set S3_ENDPOINT, the address of the storage}"

bucket="s3://${STATIC_BUCKET}"

if [[ "${1:-}" != "--index-only" ]]; then
  # Files with a hash in their name never change: browsers may keep them for a year.
  aws s3 cp dist/assets "${bucket}/assets" --recursive \
      --endpoint-url "${S3_ENDPOINT}" \
      --cache-control "public, max-age=31536000, immutable"
fi

if [[ "${1:-}" != "--assets-only" ]]; then
  # index.html names the current files: browsers must check it on every visit.
  aws s3 cp dist/index.html "${bucket}/index.html" \
      --endpoint-url "${S3_ENDPOINT}" \
      --cache-control "no-cache"
fi
```

The hashed files go first. Until `index.html` is replaced, no browser asks
for them, so uploading them early does no harm. Once `index.html` points to
them, they are all there. The script never deletes old files: a user who
loaded the previous `index.html` a minute ago still needs the previous
JavaScript. A lifecycle rule in the bucket removes files that are older
than 30 days.

The backend and the frontend change together, so their order matters
too. During a release, the pipeline calls the script twice: with
`--assets-only` as soon as the frontend is built, and with `--index-only`
only after Argo CD reports that the new backend is running. Changes to
the frontend API are additive within a release, so the old frontend keeps
working with the new backend for the few minutes in between
([Chapter 10](10-change-over-time.md)).

## Local development

### Dev Services

For development and tests, Quarkus Dev Services start what the backend
needs, in containers, with the same versions as production:

| Service | Started for |
| --- | --- |
| PostgreSQL with pgvector, one container per datasource | Persistence, migrations, vector search |
| A Kafka-compatible broker | Events between modules |
| Keycloak, with the realm from `helpdesk-realm.json` | Login and permissions |
| S3-compatible storage, with the buckets | Attachments |
| Grafana with Mimir, Loki, and Tempo | Observability |

Nothing needs to be installed except Java and a container runtime. A new
developer clones the repository, runs `./mvnw quarkus:dev -pl app`
([Chapter 11](11-project-setup.md)), and has a working backend. The model
is the exception: Ollama runs on the developer's machine, because a model
in a container without a GPU is too slow to be useful
([Chapter 19](19-ai-features.md)).

### Docker Compose

Dev Services serve the backend developer. To see the whole system, as a
user would, Docker Compose starts everything together, including the
backend as a container image. The file `deploy/compose/compose.yaml`
describes it, and the versions are pinned in `deploy/compose/.env` to the
same versions as production. A shortened version, without the health
checks:

```yaml
name: helpdesk

services:
  postgres:
    image: pgvector/pgvector:${POSTGRES_VERSION}
    environment:
      POSTGRES_PASSWORD: local
    volumes:
      - ./postgres:/docker-entrypoint-initdb.d:ro   # one schema and one user per module

  kafka:
    image: apache/kafka:${KAFKA_VERSION}
    environment:
      KAFKA_AUTO_CREATE_TOPICS_ENABLE: "false"     # as in production: topics are code
      # the listeners of a single broker follow

  topics:                                          # creates the topics, then ends
    image: apache/kafka:${KAFKA_VERSION}
    depends_on:
      kafka: { condition: service_healthy }
    entrypoint: ["/scripts/create-topics.sh"]
    volumes:
      - ./kafka:/scripts:ro

  keycloak:
    image: quay.io/keycloak/keycloak:${KEYCLOAK_VERSION}
    command: start-dev --import-realm
    environment:
      KC_HOSTNAME: http://localhost:8180
      KC_HOSTNAME_BACKCHANNEL_DYNAMIC: "true"
    volumes:
      # Keycloak imports a file only if its name matches the realm, here "company".
      - ../../backend/app/src/test/resources/helpdesk-realm.json:/opt/keycloak/data/import/company-realm.json:ro
    ports:
      - "8180:8080"

  helpdesk:
    image: ${HELPDESK_IMAGE}
    depends_on:
      postgres: { condition: service_healthy }
      topics: { condition: service_completed_successfully }
      keycloak: { condition: service_healthy }
    environment:
      HELPDESK_DB_URL: jdbc:postgresql://postgres:5432/helpdesk
      KEYCLOAK_URL: http://keycloak:8080
      KAFKA_BOOTSTRAP_SERVERS: kafka:9092
      # The local Kafka has no TLS and no users; production's settings are replaced.
      _PROD_KAFKA_SECURITY_PROTOCOL: PLAINTEXT
      S3_ENDPOINT: http://s3.localhost:4566
      # the database users, the secrets, and the other addresses follow

  gateway:
    image: nginx:${NGINX_VERSION}
    volumes:
      - ./gateway/nginx.conf:/etc/nginx/conf.d/default.conf:ro
      - ../../frontend/dist:/usr/share/nginx/html:ro
    ports:
      - "8080:8080"

  # the storage, with LocalStack, and Grafana's all-in-one image follow
```

The initialization script in `deploy/compose/postgres/` creates the four
schemas and users, exactly as the database team does in production, so the
local system has the same borders between modules. Kafka creates no topic
on its own, as in production, so the `topics` service creates them before
the backend starts. The backend runs with its production profile, and the
environment replaces only what differs, such as Kafka's security protocol.

The browser and the backend must reach Keycloak and the storage under the
same names, because those names appear in tokens and in download links.
Keycloak therefore announces `localhost:8180` as its address, which the
browser reaches through the published port, and answers the backend at
`keycloak:8080`. The storage has the second name `s3.localhost`: browsers
resolve every name under `.localhost` to the computer they run on, and
inside Compose the name belongs to the storage's container, so the same
download link works for both.

The gateway is a small nginx that stands in for the company's API gateway
([Chapter 23](23-running-on-kubernetes.md)): it serves the frontend's files
and forwards the API, the login, the partner API, and the MCP server to the
backend. The session cookie of [Chapter 17](17-security-with-keycloak.md)
is larger than nginx's default buffer for response headers, so the gateway
raises it to 64 KB. The end-to-end tests of [Chapter 20](20-testing.md) run
against this setup, in the pipeline and on a developer's machine. With
`--wait`, Compose returns only when every health check passes. The
backend's check asks the readiness check of Quarkus, so the tests never
meet a backend that is still starting:

```console
$ docker compose up -d --wait
```

## The pipeline

The pipeline runs on every pull request and on every commit to the main
branch. Its jobs follow the levels of the test suite, from fast to slow:

| Job | What it does | When |
| --- | --- | --- |
| Backend | Compiles, runs the core, adapter, contract, and architecture tests | Every push |
| API contract | Compares the partner API with the last release using oasdiff | Every push |
| Frontend | Checks that the generated API types are current, lints, runs the component tests, builds | Every push |
| Infrastructure | `terraform fmt` and `validate`, a plan for each environment, policy checks with Conftest, `helm lint`, and a check of the chart's manifests with kubeconform | Every push |
| Migrations | Runs the migrations of the last release on an empty database, loads the release's sample data, then runs the new migrations | Every push |
| End to end | Starts Docker Compose and runs the Playwright tests | Every push |
| Security | Scans the dependencies and the image for known vulnerabilities | Every push |
| Release | Builds and pushes the image, signs it, attaches its software bill of materials, registers the event schemas, uploads the frontend, updates the test environment | Main branch only |

The evaluation of the triage model is not part of this pipeline. It needs
the AI gateway's test environment, costs money for every run, and its
result depends on a model that can change without a commit. A workflow of
its own runs it every night, and in pull requests that change the prompt
or the model ([Chapter 20](20-testing.md)).

A shortened version of the workflow shows its shape:

```yaml
name: helpdesk

on:
  push:
    branches: [main]
    paths:
      - "docs/modern-business-applications-java/code/**"
      - ".github/workflows/helpdesk.yml"
  pull_request:
    paths:
      - "docs/modern-business-applications-java/code/**"
      - ".github/workflows/helpdesk.yml"

permissions:
  contents: read

jobs:
  backend:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - uses: actions/setup-java@d1374f8ac74474200d16ef8ecee22c7ae7a51880 # v6.3.0
        with:
          distribution: temurin
          java-version: "25"
          cache: maven
      - name: Build and test
        working-directory: docs/modern-business-applications-java/code/backend
        run: ./mvnw -B --no-transfer-progress verify

  frontend:
    runs-on: ubuntu-24.04
    defaults:
      run:
        working-directory: docs/modern-business-applications-java/code/frontend
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - uses: actions/setup-node@8fccf151e3ba8038c300f83b40c8fd1e94f9c5ce # v7.2.0
        with:
          node-version: "24"
          cache: npm
          cache-dependency-path: docs/modern-business-applications-java/code/frontend/package-lock.json
      - run: npm ci
      - name: Check that the API types are current
        run: npm run generate-api && git diff --exit-code src/api
      - run: npm run lint
      - run: npm test -- --run
      - run: npm run build

  # api-contract, infrastructure, migrations, end-to-end, and security

  release:
    if: github.ref == 'refs/heads/main' && vars.HELPDESK_RELEASE == 'true'
    needs: [backend, api-contract, frontend, infrastructure, migrations, end-to-end, security]
    runs-on: ubuntu-24.04
    permissions:
      contents: write # commits the new version for the test environment
      id-token: write # signs the image without a long-lived key
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          fetch-depth: 0 # git describe needs the tags
      # build and push the image with Jib, sign it, attach the bill of materials,
      # register the event schemas, upload the frontend's files, update the test
      # environment, wait for Argo CD, and upload index.html
```

The workflow runs only when something in the book's `code/` folder or the
workflow itself changes, so a change to a chapter does not build the
helpdesk. Every
job gets only the permission to read the repository; the release alone may
push a commit and request the token that signs the image.

The infrastructure job deserves a word. It runs `terraform plan` for each
environment with read-only credentials, and keeps the plans with the
pipeline's run, so that the reviewer of a pull request sees what would
change in Keycloak, Kafka, Grafana, and the gateway. Each configuration
declares only that its state lives in an HTTP backend; the address of each
department's state comes from the pipeline. The plans are also checked
against the company's rules with Conftest, such as "no topic without a
retention time" ([Chapter 09](09-running-in-the-cloud.md)). The pipeline
itself never applies them. After the merge, each providing department's
pipeline does, with its own credentials.

Plans, the company's Terraform modules, and the release need systems that
exist only inside the company. Those steps run only where a repository
variable says that the systems are reachable, such as
`vars.HELPDESK_RELEASE` for the release. Everywhere else, the job still
checks the format, validates every configuration whose modules are public,
and renders the chart for each environment. kubeconform checks the rendered
manifests against the schemas of the cluster's Kubernetes version, and
against the external secrets' resource definition, without needing a
cluster.

### Releasing to an environment

The release job does not deploy anything itself. It writes the new version
into the configuration of the test environment, in
`deploy/helm/helpdesk/values-test.yaml`, and commits the change. Argo CD
notices the commit and rolls out the new image
([Chapter 23](23-running-on-kubernetes.md)). Once Argo CD reports the
rollout healthy, a last step uploads the new `index.html` to the test
bucket.

Promotion to production is a pull request that copies the same version into
`values-prod.yaml`. It is reviewed like any other change, often by someone
from operations, and merging it is the release. A rollback is a pull
request that sets the previous version. Every release and every rollback is
therefore a commit, with an author, a reviewer, and a reason.

## The supply chain

Every dependency the helpdesk uses becomes part of what it runs. The
pipeline therefore scans the Maven and npm dependencies and the finished
image with Trivy for known vulnerabilities, and fails on critical findings
that have a fix. The release creates a software bill of materials (SBOM),
a list of every component in the image with its version, and attaches it
to the image in the registry, so that the security team can answer "are we
affected?" within minutes when the next vulnerability is published. And it
signs the image with cosign, without a long-lived key: GitHub's identity
token for the workflow proves who built it, so that the cluster can refuse
images that the pipeline did not build.

```bash
cosign sign --yes "${IMAGE}@${DIGEST}"
cosign attest --yes --type cyclonedx --predicate helpdesk.cdx.json "${IMAGE}@${DIGEST}"
```

The pipeline is part of the supply chain too. A tag such as `v7` of an
action can be moved to other code, by its owner or by an attacker, so the
workflow refers to each action by the hash of its commit and keeps the
version as a comment. Renovate updates both. The command-line tools the
pipeline downloads, such as oasdiff and kubeconform, are pinned to a
version and checked against that version's checksum before they run.

## The theory behind this chapter

Configuration per environment, GitOps, static content with hashed file
names, and testing infrastructure code come from
[Chapter 09](09-running-in-the-cloud.md). Running every piece of
infrastructure locally comes from the start page's third rule, and the
levels of the pipeline from [Chapter 08](08-testing-strategy.md).
