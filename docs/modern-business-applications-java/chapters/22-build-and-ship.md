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
| `deploy/compose/` | Docker Compose for running the whole system locally |
| `.github/workflows/helpdesk.yml` (at the repository root) | The pipeline |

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
quarkus.jib.base-jvm-image=registry.example.com/base/java-25-runtime@sha256:4c1d...
```

The base image comes from the company's registry, not from the internet.
The platform team maintains it, scans it, and updates it with security
fixes; the helpdesk refers to it by digest, so that a build always uses
exactly the image that was approved, and Renovate proposes an update when
a new one is published ([Chapter 24](24-evolving.md)). The image runs the
application as a non-root user.

The pipeline builds and pushes the image with one command:

```console
$ ./mvnw -B package -pl app -am \
    -Dquarkus.container-image.build=true \
    -Dquarkus.container-image.push=true \
    -Dquarkus.container-image.tag="$VERSION"
```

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

bucket="s3://${STATIC_BUCKET}"

# Files with a hash in their name never change: browsers may keep them for a year.
aws s3 cp dist/assets "${bucket}/assets" --recursive \
    --endpoint-url "${S3_ENDPOINT}" \
    --cache-control "public, max-age=31536000, immutable"

# index.html names the current files: browsers must check it on every visit.
aws s3 cp dist/index.html "${bucket}/index.html" \
    --endpoint-url "${S3_ENDPOINT}" \
    --cache-control "no-cache"
```

The hashed files go first. Until `index.html` is replaced, no browser asks
for them, so uploading them early does no harm. Once `index.html` points to
them, they are all there. The script never deletes old files: a user who
loaded the previous `index.html` a minute ago still needs the previous
JavaScript. A lifecycle rule in the bucket removes files that are older
than 30 days.

The backend and the frontend change together, so their order matters
too. During a release, the pipeline uploads the new `index.html` only after
Argo CD reports that the new backend is running. Changes to the frontend
API are additive within a release, so the old frontend keeps working with
the new backend for the few minutes in between ([Chapter 10](10-change-over-time.md)).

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
same versions as production:

```yaml
services:
  postgres:
    image: pgvector/pgvector:${POSTGRES_VERSION}
    environment:
      POSTGRES_PASSWORD: local
    volumes:
      - ./postgres:/docker-entrypoint-initdb.d   # one schema and one user per module

  kafka:
    image: apache/kafka:${KAFKA_VERSION}

  keycloak:
    image: quay.io/keycloak/keycloak:${KEYCLOAK_VERSION}
    command: start-dev --import-realm
    volumes:
      - ../../backend/app/src/test/resources/helpdesk-realm.json:/opt/keycloak/data/import/helpdesk-realm.json

  helpdesk:
    image: registry.example.com/helpdesk/helpdesk:local
    depends_on: [postgres, kafka, keycloak]
    environment:
      HELPDESK_DB_URL: jdbc:postgresql://postgres:5432/helpdesk
      KEYCLOAK_URL: http://keycloak:8080
      KAFKA_BOOTSTRAP_SERVERS: kafka:9092
    ports:
      - "8080:8080"

  # storage, the Grafana stack, and a small gateway for the frontend follow
```

The initialization script in `deploy/compose/postgres/` creates the four
schemas and users, exactly as the database team does in production, so the
local system has the same borders between modules. The end-to-end tests of
[Chapter 20](20-testing.md) run against this setup, in the pipeline and on
a developer's machine.

## The pipeline

The pipeline runs on every pull request and on every commit to the main
branch. Its jobs follow the levels of the test suite, from fast to slow:

| Job | What it does | When |
| --- | --- | --- |
| Backend | Compiles, runs the core, adapter, contract, and architecture tests | Every push |
| API contract | Compares the OpenAPI description with the last release using oasdiff | Every push |
| Frontend | Checks that the generated API types are current, lints, runs the component tests, builds | Every push |
| Infrastructure | `terraform fmt` and `validate`, a plan for each environment, policy checks with Conftest, `helm lint`, and an installation of the chart in kind | Every push |
| Migrations | Runs the new migrations against the schema of the last release | Every push |
| End to end | Starts Docker Compose and runs the Playwright tests | Every push |
| Security | Scans dependencies and the image for known vulnerabilities, creates a software bill of materials | Every push |
| Release | Builds and pushes the image, signs it, registers event schemas, uploads the frontend, updates the test environment | Main branch only |

A shortened version of the workflow shows its shape:

```yaml
name: helpdesk

on:
  push:
    branches: [main]
  pull_request:

jobs:
  backend:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: "25"
          cache: maven
      - name: Build and test
        working-directory: code/backend
        run: ./mvnw -B verify
      - name: Check the API for breaking changes
        run: code/api/check-breaking-changes.sh

  frontend:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: code/frontend
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: "22"
          cache: npm
          cache-dependency-path: code/frontend/package-lock.json
      - run: npm ci
      - run: npm run generate-api && git diff --exit-code src/api
      - run: npm test -- --run
      - run: npm run build

  release:
    if: github.ref == 'refs/heads/main'
    needs: [backend, frontend, infrastructure, end-to-end, security]
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      # build and push the image with Jib, sign it, register the event schemas,
      # upload the frontend to the test bucket, and update the test environment
```

The infrastructure job deserves a word. It runs `terraform plan` for each
environment with read-only credentials, and attaches the plans to the
pull request, so that the reviewer sees what would change in Keycloak,
Kafka, Grafana, and the gateway. The plans are also checked against the
company's rules with Conftest, such as "no topic without a retention time"
([Chapter 09](09-running-in-the-cloud.md)). The pipeline itself never
applies them. After the merge, each providing department's pipeline does,
with its own credentials.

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
image for known vulnerabilities, and fails on critical findings that have
a fix. It creates a software bill of materials (SBOM), a list of every
component in the image with its version, and stores it with the image, so
that the security team can answer "are we affected?" within minutes when
the next vulnerability is published. And it signs the image, so that the
cluster can refuse images that the pipeline did not build.

## The theory behind this chapter

Configuration per environment, GitOps, static content with hashed file
names, and testing infrastructure code come from
[Chapter 09](09-running-in-the-cloud.md). Running every piece of
infrastructure locally comes from the start page's third rule, and the
levels of the pipeline from [Chapter 08](08-testing-strategy.md).
