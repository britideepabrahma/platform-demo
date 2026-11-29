# Platform Demo – GitOps, Observability & Infrastructure as Code

![app-orders](https://github.com/britideepabrahma/platform-demo/actions/workflows/app-orders.yml/badge.svg)
![infra](https://github.com/britideepabrahma/platform-demo/actions/workflows/infra.yml/badge.svg)

A hands-on platform engineering project: a small microservice deployed to Kubernetes via **GitOps (ArgoCD)**, instrumented with **OpenTelemetry**, monitored with **Prometheus/Grafana**, traced in **Jaeger** and **Datadog**, with infrastructure defined in **Terraform** – including a production-style **AWS EKS** setup that is validated and security-scanned in CI.

The whole project runs locally at **zero cost**.

## Tech stack

| Area | Tools |
|---|---|
| Container orchestration | Kubernetes (kind locally, EKS design for AWS) |
| Infrastructure as Code | Terraform (local cluster + AWS VPC/EKS modules) |
| GitOps | ArgoCD (app-of-apps pattern) |
| Metrics & alerting | Prometheus, Grafana, PrometheusRule alerts |
| Tracing | OpenTelemetry, OTel Collector, Jaeger |
| Commercial APM | Datadog (via OTel Collector exporter) |
| CI/CD | GitHub Actions, GitHub Container Registry |
| Security scanning | checkov, tflint |

## Architecture

```mermaid
flowchart LR
    dev[Developer] -->|git push| gh[GitHub repo]
    gh -->|GitHub Actions| ci[Test + build image]
    ci -->|push| ghcr[GHCR]
    ci -->|commit new image tag| gh
    gh -->|watches| argo[ArgoCD]

    subgraph k8s[Kubernetes cluster]
        argo -->|deploys| app[orders service]
        argo -->|deploys| otel[OTel Collector]
        argo -->|deploys| prom[Prometheus + Grafana]
        argo -->|deploys| jaeger[Jaeger]
        app -->|OTLP traces + metrics| otel
        otel -->|traces| jaeger
        otel -->|metrics| prom
    end

    otel -->|traces + metrics| dd[Datadog]
```

**Key idea:** the application is instrumented once with OpenTelemetry. The Collector decides where data goes, so switching or adding observability vendors requires **no application code changes**.

## Repository structure

```
platform-demo/
├── apps/orders/            # FastAPI service + Dockerfile + tests
├── gitops/
│   ├── root-app.yaml       # ArgoCD root application (app of apps)
│   ├── apps/               # one ArgoCD Application per component
│   ├── services/orders/    # Kubernetes manifests for the service
│   └── platform/           # Jaeger, alert rules
├── infra/
│   ├── local/              # Terraform: kind cluster + ArgoCD
│   ├── modules/            # Terraform: AWS network + EKS modules
│   └── envs/prod/          # Terraform: production environment (validate-only)
├── observability/          # Grafana dashboards
├── scripts/                # up.sh / down.sh
└── .github/workflows/      # CI pipelines
```

## Quick start

**Prerequisites:** Docker (8 GB RAM recommended), kind, kubectl, helm, terraform.

```bash
bash scripts/up.sh          # creates cluster, installs ArgoCD, hands over to GitOps
kubectl get applications -n argocd   # wait until all are Synced/Healthy (5–10 min)
```

Access the UIs (one terminal each):

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443                    # ArgoCD   → https://localhost:8080
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80 # Grafana  → http://localhost:3000
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090
kubectl -n observability port-forward svc/jaeger 16686:16686                 # Jaeger   → http://localhost:16686
kubectl -n demo port-forward svc/orders 8000:80                              # the app
```

Tear down:

```bash
bash scripts/down.sh
```

Optional Datadog export: `DD_API_KEY=your_key bash scripts/up.sh`

## How it works

### GitOps with ArgoCD
A single root Application points at `gitops/apps/`. Every component (the service, Prometheus stack, OTel Collector, Jaeger, alert rules) is an ArgoCD Application defined in Git. Nothing is applied manually with `kubectl` – a change in Git is the only way to change the cluster. Self-healing is enabled: manual changes in the cluster are reverted automatically.

### CI/CD
1. A push to `apps/orders/` runs tests, builds the image and pushes it to GHCR, tagged with the commit SHA.
2. The pipeline commits the new tag to `gitops/services/orders/deployment.yaml`.
3. ArgoCD detects the change and rolls out the new version.

Changes to `infra/` trigger `terraform fmt`, `validate`, `tflint` and `checkov`.

### Observability
- The service uses OpenTelemetry **auto-instrumentation** (no tracing code in the app).
- The **OTel Collector** receives traces and metrics and fans them out to Jaeger, Prometheus and Datadog.
- Health-check endpoints are excluded from tracing to reduce noise.
- A Grafana dashboard shows request rate, error rate and p95 latency.
- A `PrometheusRule` fires `OrdersHighErrorRate` when more than 5% of requests fail for 2 minutes.

### Failure testing
The service has a `/chaos` endpoint that injects latency and errors:

```bash
curl -X POST "localhost:8000/chaos?latency_ms=800&error_rate=0.3"   # break it
curl -X POST "localhost:8000/chaos?latency_ms=0&error_rate=0"       # fix it
```

With chaos enabled, the problem is visible in every layer: slow and failed traces in Jaeger and Datadog, an error spike in Grafana, and the alert moving from Pending to Firing in Prometheus.

## Screenshots

| | |
|---|---|
| ArgoCD application tree | ![ArgoCD](docs/screenshots/argocd.png) |
| Grafana dashboard during chaos test | ![Grafana](docs/screenshots/grafana.png) |
| Alert firing in Prometheus | ![Alert](docs/screenshots/alert-firing.png) |
| Failed trace in Jaeger | ![Jaeger](docs/screenshots/jaeger.png) |
| Same service in Datadog APM | ![Datadog](docs/screenshots/datadog.png) |

## Cloud infrastructure (AWS)

`infra/modules/` and `infra/envs/prod/` define a production-style AWS setup:

- **VPC** across 2 availability zones with public and private subnets and a NAT gateway
- **VPC flow logs** to CloudWatch, deny-all default security group
- **EKS cluster** with a private-only API endpoint, KMS encryption for Kubernetes Secrets and full control plane logging
- **Managed node group** in private subnets with least-privilege IAM roles
- **S3 remote state** with native state locking

**This environment is intentionally not deployed.** The EKS control plane, NAT gateway and worker nodes are billed hourly, so the code is validated, linted and security-scanned in CI instead to keep the project at zero cost. checkov initially reported 6 findings, all of which were fixed; any remaining skips are documented inline with a reason.

To deploy it for real: create the S3 state bucket, configure AWS credentials, then run `terraform init`, `terraform plan` and `terraform apply` in `infra/envs/prod`.

## Design decisions

- **OpenTelemetry instead of vendor SDKs:** vendor-neutral instrumentation; backends can be added or replaced in the Collector config only.
- **Collector as a central pipeline:** one place to filter, batch and route telemetry instead of configuring every service.
- **App-of-apps pattern:** the whole platform is reproducible from one `kubectl apply`.
- **Pinned Helm chart versions:** reproducible deployments, upgrades happen deliberately through Git.
- **Image tags = commit SHA:** every running version is traceable to a commit; no ambiguous `latest` in deployments.
- **Plain AWS resources instead of community modules:** shows the actual building blocks of EKS (networking, IAM, cluster, node group).
- **Secrets never in Git:** the Datadog API key is created as a Kubernetes Secret at runtime.

## Possible next steps

- Progressive delivery with Argo Rollouts (canary with automatic rollback based on Prometheus metrics)
- External Secrets Operator for secret management
- Second service to demonstrate distributed traces across services
- Load testing with k6

## Author

Britideepa Brahma – [LinkedIn](https://linkedin.com/in/britideepa)