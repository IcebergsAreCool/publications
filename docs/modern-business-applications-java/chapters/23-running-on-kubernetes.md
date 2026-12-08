# 23 — Running on Kubernetes

!!! abstract "In short"
    - The platform team gives the helpdesk a namespace per environment. The
      helpdesk deploys only stateless parts into it: its own instances and
      Grafana Alloy.
    - A Helm chart describes them, with one values file per environment.
      Argo CD applies the chart from Git and keeps the namespace in that
      state.
    - Everything else is outside the cluster and provided by other
      departments. The application reaches each service over TLS, with its
      own credentials from the company's secret store.
    - The helpdesk's share of those services is described in Terraform:
      Keycloak, Kafka, buckets, Grafana, log monitoring, and the gateway's
      routes.
    - After every deployment, a smoke test checks that the application
      reaches the real services of that environment.

## The problem: a namespace and a list of addresses

On the first day in a new environment, the application team receives a
Kubernetes namespace, `helpdesk-prod`, and a list: the address of the
database, the Kafka brokers, the Keycloak realm, the storage, the AI
gateway, and the Grafana stack. Each address comes with an owner, a way to
get credentials, and rules. The team's job is to get the helpdesk running
in that namespace, connected to all of them, in a way that the next
environment can repeat exactly.

[Chapter 09](09-running-in-the-cloud.md) explained the setting. This
chapter does the work.

## What this chapter builds

| Path under `code/deploy/` | What it holds |
| --- | --- |
| `helm/helpdesk/` | The Helm chart: the application, Alloy, the smoke test, and their configuration |
| `helm/helpdesk/files/` | Alloy's configuration and the smoke test's script |
| `helm/helpdesk/values-*.yaml` | The values for each environment, including the image version |
| `argocd/` | The Argo CD applications, one per environment |
| `terraform/` | The helpdesk's share of the shared services |
| `terraform/gateway/` | Routes, token checks, and rate limits for the API gateway |

## What runs in the namespace

| Object | Purpose |
| --- | --- |
| Deployment `helpdesk` | The application, with at least two instances, in production three |
| Service `helpdesk` | A stable address for the instances inside the cluster |
| Ingress `helpdesk` | Tells the platform's ingress to pass the gateway's requests to the application, and the browser's telemetry to Alloy |
| ConfigMap `helpdesk-config` | Addresses and settings of this environment |
| ExternalSecrets `helpdesk-secrets`, `alloy-secrets`, `helpdesk-smoke-test` | Passwords, keys, and client secrets, read from the company's secret store |
| PodDisruptionBudget | Keeps at least one instance running while the platform team maintains the nodes |
| NetworkPolicies | Allow traffic in only from the platform's ingress, and out only to the known services |
| Deployment and Service `alloy` | Receives the application's and the browser's telemetry and forwards it |
| Job `helpdesk-smoke-test` | Checks each new version against the real services, after every sync |

There is no database, no Kafka, no Keycloak, and no volume with data in
this list. Everything in the namespace can be deleted and recreated from
Git in a few minutes, without losing anything.

## The Helm chart

The chart lives in `deploy/helm/helpdesk/`. Its templates are the same for
every environment; what differs is in the values files. The most important
template is the deployment:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: helpdesk
spec:
  replicas: {{ .Values.replicas }}
  strategy:
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: 1
  selector:
    matchLabels:
      app.kubernetes.io/name: helpdesk
  template:
    metadata:
      labels:
        app.kubernetes.io/name: helpdesk
      annotations:
        checksum/config: {{ include (print $.Template.BasePath "/configmap.yaml") . | sha256sum }}
    spec:
      terminationGracePeriodSeconds: 45
      automountServiceAccountToken: false
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: topology.kubernetes.io/zone
          whenUnsatisfiable: ScheduleAnyway
          labelSelector:
            matchLabels:
              app.kubernetes.io/name: helpdesk
      containers:
        - name: helpdesk
          image: "{{ .Values.image.repository }}:{{ required "image.tag is set per environment" .Values.image.tag }}"
          ports:
            - name: http
              containerPort: 8080
          envFrom:
            - configMapRef:
                name: helpdesk-config
            - secretRef:
                name: helpdesk-secrets
          resources:
            requests:
              cpu: {{ .Values.resources.cpu }}           # 500m
              memory: {{ .Values.resources.memory }}     # 768Mi
            limits:
              memory: {{ .Values.resources.memory }}
          startupProbe:
            httpGet:
              path: /q/health/started
              port: 8080
            periodSeconds: 2
            failureThreshold: 60
          readinessProbe:
            httpGet:
              path: /q/health/ready
              port: 8080
          livenessProbe:
            httpGet:
              path: /q/health/live
              port: 8080
          lifecycle:
            preStop:
              sleep:
                seconds: 5
          securityContext:
            runAsNonRoot: true
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: [ALL]
          volumeMounts:
            - name: tmp
              mountPath: /tmp
      volumes:
        - name: tmp
          emptyDir: {}
```

A few settings carry decisions from [Chapter 09](09-running-in-the-cloud.md).

**Rollouts never reduce capacity.** With `maxUnavailable: 0`, Kubernetes
starts a new instance and waits until it is ready before it stops an old
one. During those minutes, old and new versions run side by side, which is
why migrations and API changes must be compatible with the previous
version ([Chapter 10](10-change-over-time.md)). When several instances
start at once, Flyway's lock in the database lets exactly one of them run
the migrations; the others wait.

**The probes are the health checks of
[Chapter 21](21-observability.md).** The startup probe gives the first
start up to two minutes, for the migrations. After that, readiness decides
whether an instance receives traffic, and liveness whether it is
restarted.

**Stopping is orderly.** When Kubernetes stops an instance, the `preStop`
pause gives the cluster a few seconds to stop sending it new requests.
Then Quarkus finishes the requests in progress, commits the Kafka offsets
of processed events, and ends. The 45 seconds of grace are enough for all
of it.

**Resources are honest.** The memory request equals the limit, so an
instance is never killed because the node runs short. There is a CPU
request, which the scheduler uses, but no CPU limit, so that an instance
can use idle CPU during startup instead of being throttled.

**The container has no privileges.** It runs as a non-root user, cannot
gain privileges, has none of Linux's capabilities, and cannot write to its
file system except `/tmp`, where uploads wait for their checks
([Chapter 14](14-persistence.md)). It gets no token for the Kubernetes API
either, because the helpdesk never calls it.

**Configuration counts as a change.** The checksum of the ConfigMap is an
annotation of the pods, so a change of an address or setting rolls out new
instances, like a new image does.

### Values per environment

Each environment has a small values file. Production's looks like this:

```yaml
replicas: 3

image:
  repository: registry.example.com/helpdesk/helpdesk
  tag: 1.9.0-42-g3f9a2c1

host: helpdesk.example.com

config:
  ENVIRONMENT: production
  HELPDESK_DB_URL: jdbc:postgresql://pg-prod.db.example.com:5432/helpdesk?sslmode=verify-full
  KEYCLOAK_URL: https://login.example.com
  KAFKA_BOOTSTRAP_SERVERS: kafka-prod.messaging.example.com:9093
  S3_ENDPOINT: https://s3.storage.example.com
  AI_GATEWAY_URL: https://ai-gateway.example.com
  MALWARE_SCANNER_URL: https://scanner.storage.example.com/v1/scan
  OTEL_EXPORTER_ENDPOINT: http://alloy:4317

secrets:
  store: company-vault
  path: helpdesk/prod

alloy:
  secretsPath: helpdesk/prod-alloy

smokeTest:
  knownTicket: HD-000001
```

The keys under `config` are the environment variables that
`application.properties` refers to, such as `${HELPDESK_DB_URL}`. The image
tag is the line that the pipeline changes for a release
([Chapter 22](22-build-and-ship.md)). What is the same everywhere, such as
the resources, the ingress class, and the images of Alloy and the smoke
test, is in `values.yaml`, which Argo CD reads first.

### Secrets

Passwords and keys never appear in Git, not even encrypted. The platform
team runs the External Secrets Operator, which reads secrets from the
company's secret store and creates Kubernetes secrets from them. The chart
only says where to look:

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: helpdesk-secrets
spec:
  refreshInterval: 1h
  secretStoreRef:
    kind: ClusterSecretStore
    name: {{ .Values.secrets.store }}
  target:
    name: helpdesk-secrets
  dataFrom:
    - extract:
        key: {{ required "secrets.path is set per environment" .Values.secrets.path }}
```

The entry `helpdesk/prod` in the secret store holds one value per variable:
`TICKETS_DB_USER`, `TICKETS_DB_PASSWORD`, `TICKETS_KAFKA_PASSWORD`,
`HELPDESK_OIDC_SECRET`, `AI_GATEWAY_KEY`, and so on, for each module. The
departments that own the services write the values there; the application
team never sees most of them. Alloy and the smoke test read their own
entries, `helpdesk/prod-alloy` and `helpdesk/prod-smoke-test`, so that each
holds only the credentials it needs.

## Grafana Alloy

Alloy runs as a small deployment in the namespace. It receives OTLP from the
application, and the browser's telemetry from the Faro SDK through the
gateway, and forwards everything to the services outside the cluster
([Chapter 21](21-observability.md)). Its configuration is the file
`files/config.alloy` of the chart, shortened here:

```hcl
otelcol.receiver.otlp "default" {
  grpc {}
  output {
    metrics = [otelcol.processor.batch.default.input]
    logs    = [otelcol.processor.batch.default.input]
    traces  = [otelcol.processor.batch.default.input]
  }
}

faro.receiver "browser" {
  server {
    listen_address       = "0.0.0.0"
    listen_port          = 12347
    cors_allowed_origins = [sys.env("FARO_ALLOWED_ORIGIN")]
  }
  output {
    logs   = [otelcol.receiver.loki.browser.receiver]
    traces = [otelcol.processor.batch.default.input]
  }
}

otelcol.processor.batch "default" {
  output {
    metrics = [otelcol.exporter.otlphttp.grafana.input]
    logs    = [otelcol.exporter.otlphttp.grafana.input, otelcol.exporter.otlphttp.log_monitoring.input]
    traces  = [otelcol.exporter.otlphttp.grafana.input]
  }
}

otelcol.exporter.otlphttp "grafana" {
  client {
    endpoint = sys.env("GRAFANA_OTLP_ENDPOINT")
    auth     = otelcol.auth.basic.grafana.handler
  }
}

otelcol.exporter.otlphttp "log_monitoring" {
  client {
    endpoint = sys.env("LOG_MONITORING_OTLP_ENDPOINT")
    auth     = otelcol.auth.bearer.log_monitoring.handler
  }
}
```

The logs go to two places: to Loki, through the Grafana stack's OTLP
endpoint, and to the log monitoring, which opens incidents. The
credentials for both come from the ExternalSecret `alloy-secrets`: a user
and a token for Grafana, and a token for the log monitoring.

The browser sends its telemetry to `/faro/collect`, under the helpdesk's
own address. The gateway removes `/faro` from the path, because the Faro
receiver accepts data at `/collect`, and the Ingress passes that path to
Alloy's Service. The receiver accepts data only from pages of the
helpdesk's own origin, which the chart sets in `FARO_ALLOWED_ORIGIN`.

## Argo CD

The platform team runs Argo CD, and gives the helpdesk an Argo CD *project*
that may deploy only into the helpdesk's namespaces. Within it, one
application per environment points to the chart and its values:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: helpdesk-prod
  namespace: argocd
spec:
  project: helpdesk
  source:
    repoURL: https://git.example.com/helpdesk/helpdesk.git
    targetRevision: main
    path: docs/modern-business-applications-java/code/deploy/helm/helpdesk
    helm:
      valueFiles:
        - values.yaml
        - values-prod.yaml
  destination:
    server: https://kubernetes.default.svc
    namespace: helpdesk-prod
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=false
```

With `selfHeal`, Argo CD undoes any change made by hand in the namespace,
and with `prune`, it removes objects that are no longer in the chart. The
namespace is always exactly what Git says. Someone who wants to change it
opens a pull request. The namespace itself belongs to the platform team,
so Argo CD never creates it.

## Connecting to the services outside

Each service outside the cluster is reached over an encrypted connection,
with credentials that belong to the helpdesk, and often to one of its
modules:

| Service | How the helpdesk connects | Credentials |
| --- | --- | --- |
| PostgreSQL | JDBC with `sslmode=verify-full`; one user per module, each limited to its schema | Per module, from the secret store |
| Kafka | TLS with SCRAM authentication; one user per module, limited by access rights | Per module, from the secret store |
| Keycloak | HTTPS to the realm; the backend's confidential client | Client secret, from the secret store |
| Object storage | HTTPS with the S3 protocol; one bucket per module | Access key per bucket, from the secret store |
| AI gateway | HTTPS with the OpenAI-compatible API | The helpdesk's gateway key, from the secret store |
| Grafana stack, log monitoring | OTLP over HTTPS, from Alloy | Tokens per tenant, from the secret store |

The per-module credentials are what make the borders of
[Chapter 05](05-data-and-consistency.md) real in production. For Kafka, each
module's channels log in with the module's own user:

```properties
%prod.kafka.security.protocol=SASL_SSL
%prod.kafka.sasl.mechanism=SCRAM-SHA-512
%prod.mp.messaging.outgoing.tickets-out.sasl.jaas.config=${tickets.kafka.jaas}
%prod.mp.messaging.incoming.tickets-team-events.sasl.jaas.config=${tickets.kafka.jaas}
# and so on, for every channel of the module

%prod.tickets.kafka.jaas=org.apache.kafka.common.security.scram.ScramLoginModule required \
  username="helpdesk-tickets" password="${TICKETS_KAFKA_PASSWORD}";
```

The prefix `%prod.` limits these settings to the production profile, which
every environment in the cluster uses. Dev Services and Docker Compose run
a Kafka without users, so the settings must not apply there
([Chapter 22](22-build-and-ship.md)).

The four schemas and their users, and the pgvector extension, are
requested once per environment from the database team. Everything else is
described in Terraform.

## The gateway

The API gateway sits outside the cluster, run by the edge team. The
helpdesk supplies its routes in `deploy/terraform/gateway/`, as Gateway API
resources for Envoy Gateway, which the edge team's Terraform module applies
to its gateway. The resources are templates, and Terraform fills in what
differs between environments, such as the host name and the name of the
cluster's backend. The main route in production sends each path to the
right place:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: helpdesk
spec:
  parentRefs:
    - name: company-edge
  hostnames:
    - helpdesk.example.com
  rules:
    - matches:
        - path: { type: PathPrefix, value: /api }
        - path: { type: PathPrefix, value: /.well-known/oauth-protected-resource }
        - path: { type: Exact, value: /login }
        - path: { type: Exact, value: /logout }
      backendRefs:
        - group: gateway.envoyproxy.io
          kind: Backend
          name: helpdesk-prod-cluster
    - matches:
        - path: { type: PathPrefix, value: /faro }
      filters:
        - type: URLRewrite
          urlRewrite:
            path: { type: ReplacePrefixMatch, replacePrefixMatch: / }
      backendRefs:
        - group: gateway.envoyproxy.io
          kind: Backend
          name: helpdesk-prod-cluster
    - matches:
        - path: { type: PathPrefix, value: /assets }
      backendRefs:
        - group: gateway.envoyproxy.io
          kind: Backend
          name: helpdesk-static
    - matches:
        - path: { type: PathPrefix, value: / }
      filters:
        - type: URLRewrite
          urlRewrite:
            path: { type: ReplaceFullPath, replaceFullPath: /index.html }
      backendRefs:
        - group: gateway.envoyproxy.io
          kind: Backend
          name: helpdesk-static
```

Requests for the API, the login, and the browser's telemetry go to the
cluster. Requests for `/assets` go to the static content bucket. Every
other path receives `index.html`, so that a link such as
`/tickets/HD-004711` opens the React app, which then shows the right page.

The partner API and the MCP server have a second route, `helpdesk-tokens`,
for `/partner` and `/mcp`. There, the gateway checks the access token
before a request reaches the cluster:

```yaml
apiVersion: gateway.envoyproxy.io/v1alpha1
kind: SecurityPolicy
metadata:
  name: helpdesk-tokens
spec:
  targetRefs:
    - group: gateway.networking.k8s.io
      kind: HTTPRoute
      name: helpdesk-tokens
  jwt:
    optional: true
    providers:
      - name: keycloak
        issuer: https://login.example.com/realms/company
        audiences:
          - helpdesk
        remoteJWKS:
          uri: https://login.example.com/realms/company/protocol/openid-connect/certs
        claimToHeaders:
          - claim: azp
            header: x-client-id
```

Two details refine the rule from [Chapter 09](09-running-in-the-cloud.md)
that the gateway rejects requests without a valid token. The web app's
requests to `/api` carry a session cookie, not a token, so the gateway
cannot check them; the application does. And with `optional: true`, the
gateway lets requests without any token pass, so that the application can
answer them: with a plain 401 on `/partner`, and on `/mcp` with the
discovery information that AI agents need to log in
([Chapter 17](17-security-with-keycloak.md)). A request with an invalid
token never reaches the cluster.

`claimToHeaders` copies the calling client into a header, and a
`BackendTrafficPolicy` next to it uses that header for rate limits per
client: one limit for each partner system, a stricter one for AI agents,
and a generous one for people.

The gateway reaches the cluster with mutual TLS. It presents a client
certificate, and the platform team's ingress accepts traffic for the
helpdesk only from the gateway. Nothing outside the company can talk to
the cluster directly.

## The helpdesk's share, in Terraform

All of the helpdesk's Terraform lives in `deploy/terraform/`, with one
folder per providing department:

```text
deploy/terraform/
├── keycloak/          client, permissions, roles, groups, mappers (Chapter 17)
├── kafka/             topics and access rights (Chapter 16)
├── storage/           the attachments bucket and the static content bucket
├── grafana/           dashboards and alerts (Chapter 21)
├── log-monitoring/    rules and the upload script (Chapter 21)
├── gateway/           routes, token checks, and rate limits (above)
└── environments/
    ├── test.tfvars
    └── prod.tfvars
```

Each folder is a separate Terraform configuration with its own state,
because each is applied by a different department's pipeline with that
department's credentials ([Chapter 09](09-running-in-the-cloud.md)). Each
declares only that its state lives in an HTTP backend; the department's
pipeline passes the address. The files in `environments/` hold what
differs between environments, such as host names, the list of partners,
and the rate limits. A new
environment is a new `tfvars` file, a new values file for Helm, and a new
Argo CD application. Everything else is the same code.

## After the deployment

When Argo CD has rolled out a new version, it runs a smoke test as a
*post-sync hook*: a Kubernetes job, defined in the chart, that runs once
after every sync:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: helpdesk-smoke-test
  annotations:
    argocd.argoproj.io/hook: PostSync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
spec:
  backoffLimit: 0
  template:
    metadata:
      labels:
        app.kubernetes.io/name: helpdesk-smoke-test
    spec:
      restartPolicy: Never
      containers:
        - name: smoke-test
          image: {{ .Values.smokeTest.image }}   # curl, from the company's mirror
          command: ["/bin/sh", "/smoke-test/smoke-test.sh"]
          env:
            - name: HELPDESK_URL
              value: "https://{{ .Values.host }}"
            - name: KNOWN_TICKET
              value: {{ .Values.smokeTest.knownTicket | quote }}
            - name: OPEN_TICKET
              value: {{ .Values.smokeTest.openTicket | quote }}
            # and Keycloak's token endpoint
          envFrom:
            - secretRef:
                name: helpdesk-smoke-test
          volumeMounts:
            - name: script
              mountPath: /smoke-test
      volumes:
        - name: script
          configMap:
            name: helpdesk-smoke-test   # files/smoke-test.sh
```

The smoke test is a short shell script, so it needs no image of its own,
only `curl`. It checks that every module's readiness is green, which the
NetworkPolicy allows for the smoke test's pod alone. It logs in at Keycloak
as a partner system of its own, `partner-smoke-test`, which belongs to a
test organization in every environment. Then it reads a known ticket of
that organization through the gateway and the partner API, which proves
that the gateway, the token check, the application, and the database work
together. In the test environment, where `openTicket` is set, it also
opens a ticket and waits until its status says `ASSIGNED`, which proves
the way through Kafka to the Teams module and back.

```sh
echo "A new ticket is assigned by the Teams module, through Kafka"
number="$(curl -fsS -H "Authorization: Bearer ${token}" \
    -H "Content-Type: application/json" \
    -H "Idempotency-Key: smoke-test-$(date +%s)-$$" \
    -d '{"title":"Smoke test","description":"Opened by the smoke test after a deployment.","category":"OTHER","priority":"LOW"}' \
    "${HELPDESK_URL}/partner/v1/tickets" |
  sed -n 's/.*"number":"\([^"]*\)".*/\1/p')"
[ -n "${number}" ] || fail "no ticket was opened"
attempts=0
until curl -fsS -H "Authorization: Bearer ${token}" "${HELPDESK_URL}/partner/v1/tickets/${number}" |
    grep -q '"status":"ASSIGNED"'; do
  attempts=$((attempts + 1))
  [ "${attempts}" -lt 30 ] || fail "${number} was not assigned within a minute"
  sleep 2
done
```

The same script runs against Docker Compose
([Chapter 22](22-build-and-ship.md)), with the realm's partner client, so a
change to it is tested before it reaches an environment. If the smoke test
fails, Argo CD marks the sync as failed, the alert calls the team, and the
previous version is one pull request away.

## The theory behind this chapter

The enterprise setting, the stateless cluster, health checks, the gateways,
environments, GitOps, and infrastructure as code come from
[Chapter 09](09-running-in-the-cloud.md). Credentials per module follow the
data ownership of [Chapter 05](05-data-and-consistency.md), and the token
checks at the gateway the split of [Chapter 07](07-security-and-identity.md).
