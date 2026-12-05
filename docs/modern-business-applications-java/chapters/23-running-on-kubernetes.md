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
| `helm/helpdesk/` | The Helm chart: the application, Alloy, and their configuration |
| `helm/helpdesk/values-*.yaml` | The values for each environment, including the image version |
| `argocd/` | The Argo CD applications, one per environment |
| `terraform/` | The helpdesk's share of the shared services |
| `terraform/gateway/` | Routes, token checks, and rate limits for the API gateway |

## What runs in the namespace

| Object | Purpose |
| --- | --- |
| Deployment `helpdesk` | The application, with at least two instances, in production three |
| Service `helpdesk` | A stable address for the instances inside the cluster |
| ConfigMap `helpdesk-config` | Addresses and settings of this environment |
| ExternalSecret `helpdesk-secrets` | Passwords, keys, and client secrets, read from the company's secret store |
| PodDisruptionBudget | Keeps at least one instance running while the platform team maintains the nodes |
| NetworkPolicy | Allows traffic in only from the platform's ingress, and out only to the known services |
| Deployment `alloy` | Receives the application's telemetry and forwards it |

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
    spec:
      terminationGracePeriodSeconds: 45
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: topology.kubernetes.io/zone
          whenUnsatisfiable: ScheduleAnyway
          labelSelector:
            matchLabels:
              app.kubernetes.io/name: helpdesk
      containers:
        - name: helpdesk
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          ports:
            - containerPort: 8080
          envFrom:
            - configMapRef:
                name: helpdesk-config
            - secretRef:
                name: helpdesk-secrets
          resources:
            requests:
              cpu: 500m
              memory: 768Mi
            limits:
              memory: 768Mi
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
gain privileges, and cannot write to its file system except `/tmp`, where
uploads wait for their checks ([Chapter 14](14-persistence.md)).

### Values per environment

Each environment has a small values file. Production's looks like this:

```yaml
replicas: 3

image:
  repository: registry.example.com/helpdesk/helpdesk
  tag: 1.9.0-42-g3f9a2c1

config:
  ENVIRONMENT: production
  HELPDESK_DB_URL: jdbc:postgresql://pg-prod.db.example.com:5432/helpdesk?sslmode=verify-full
  KEYCLOAK_URL: https://login.example.com
  KAFKA_BOOTSTRAP_SERVERS: kafka-prod.messaging.example.com:9093
  S3_ENDPOINT: https://s3.storage.example.com
  AI_GATEWAY_URL: https://ai-gateway.example.com
  OTEL_EXPORTER_ENDPOINT: http://alloy:4317

secrets:
  store: company-vault
  path: helpdesk/prod
```

The keys under `config` are the environment variables that
`application.properties` refers to, such as `${HELPDESK_DB_URL}`. The image
tag is the line that the pipeline changes for a release
([Chapter 22](22-build-and-ship.md)).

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
        key: {{ .Values.secrets.path }}
```

The entry `helpdesk/prod` in the secret store holds one value per variable:
`TICKETS_DB_USER`, `TICKETS_DB_PASSWORD`, `TICKETS_KAFKA_PASSWORD`,
`HELPDESK_OIDC_SECRET`, `AI_GATEWAY_KEY`, and so on, for each module. The
departments that own the services write the values there; the application
team never sees most of them.

## Grafana Alloy

Alloy runs as a small deployment in the namespace. It receives OTLP from the
application, and the browser's telemetry from the Faro SDK through the
gateway, and forwards everything to the services outside the cluster
([Chapter 21](21-observability.md)):

```hcl
otelcol.receiver.otlp "default" {
  grpc {}
  output {
    metrics = [otelcol.processor.batch.default.input]
    logs    = [otelcol.processor.batch.default.input]
    traces  = [otelcol.processor.batch.default.input]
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
  }
}
```

The logs go to two places: to Loki, through the Grafana stack's OTLP
endpoint, and to the log monitoring, which opens incidents. The
credentials for both come from the same ExternalSecret mechanism.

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
    path: code/deploy/helm/helpdesk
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
```

With `selfHeal`, Argo CD undoes any change made by hand in the namespace,
and with `prune`, it removes objects that are no longer in the chart. The
namespace is always exactly what Git says. Someone who wants to change it
opens a pull request.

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
kafka.security.protocol=SASL_SSL
kafka.sasl.mechanism=SCRAM-SHA-512
mp.messaging.outgoing.tickets-out.sasl.jaas.config=\
  org.apache.kafka.common.security.scram.ScramLoginModule required \
  username="helpdesk-tickets" password="${TICKETS_KAFKA_PASSWORD}";
```

The four schemas and their users, and the pgvector extension, are
requested once per environment from the database team. Everything else is
described in Terraform.

## The gateway

The API gateway sits outside the cluster, run by the edge team. The
helpdesk supplies its routes in `deploy/terraform/gateway/`, as Gateway API
resources for Envoy Gateway, which the edge team's Terraform module applies
to its gateway. The main route sends each path to the right place:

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

Requests for the API and the login go to the cluster. Requests for
`/assets` go to the static content bucket. Every other path receives
`index.html`, so that a link such as `/tickets/HD-004711` opens the React
app, which then shows the right page.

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
cannot check them; the application does. And for `/mcp`, the gateway lets
requests without any token pass, so that the application can answer them
with the discovery information that AI agents need to log in
([Chapter 17](17-security-with-keycloak.md)). Invalid tokens are rejected
on both routes.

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
department's credentials ([Chapter 09](09-running-in-the-cloud.md)). The
files in `environments/` hold what differs between environments, such as
host names, the number of partitions, and the list of partners. A new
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
    spec:
      restartPolicy: Never
      containers:
        - name: smoke-test
          image: "registry.example.com/helpdesk/smoke-test:{{ .Values.image.tag }}"
          envFrom:
            - secretRef:
                name: helpdesk-smoke-test
```

The smoke test logs in at Keycloak with a client of its own, reads a list
of tickets through the partner API, which proves that the gateway, the
token check, the application, and the database work together, and checks
that every module's readiness is green. In the test environment, it also
opens a ticket for a test organization, waits until the Teams module has
assigned it through Kafka, and resolves it. If the smoke test fails, Argo
CD marks the sync as failed, the alert calls the team, and the previous
version is one pull request away.

## The theory behind this chapter

The enterprise setting, the stateless cluster, health checks, the gateways,
environments, GitOps, and infrastructure as code come from
[Chapter 09](09-running-in-the-cloud.md). Credentials per module follow the
data ownership of [Chapter 05](05-data-and-consistency.md), and the token
checks at the gateway the split of [Chapter 07](07-security-and-identity.md).
