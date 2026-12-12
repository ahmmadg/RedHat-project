# Phase 3: OpenShift Deployment — Execution Plan & Task Split

**Project:** TrackFlow — Package Tracking System  
**Platform:** Red Hat OpenShift (`oc` CLI + Kubernetes/OpenShift YAML + OpenShift Console)  
**Team Lead:** Moneer (Member 2)  
**Primary Goal:** Deploy the 3-tier TrackFlow application on OpenShift with a **public `Route`** URL, clean `oc` CLI / YAML manifests, plus **Bonus (2 Marks)** for **S2I** and **OpenShift Pipelines**.

---

## 1. Phase 3 Requirements & Deliverables Mapping

| Requirement / Deliverable | Owner | Target Artifact |
| :--- | :--- | :--- |
| Database on OpenShift (`Deployment`, `PVC`, `Service`, `Secret`) | **Ahmed** | `openshift/database/*.yaml` |
| Backend on OpenShift (`Deployment`, `Service`, `ConfigMap`, `Secret`) | **Mostafa** | `openshift/backend/*.yaml` |
| **Bonus 1:** Source-to-Image (S2I) (`BuildConfig`, `ImageStream`) | **Mostafa** | `openshift/s2i/*.yaml` |
| Frontend + Public `Route` + OpenShift non-root Nginx fix | **Moneer** | `openshift/frontend/*.yaml`, `README.md` |
| **Bonus 2:** OpenShift Pipeline (Tekton `Pipeline`, `PipelineRun`) | **Rawan** | `openshift/pipeline/*.yaml` |
| `oc` CLI end-to-end deploy script & live Route smoke test | **Rawan** | `openshift/deploy.sh` |
| Demo Video (≤ 3 min on Google Drive) + Submission Form | **All (Led by Rawan & Moneer)** | Google Drive link + Google Form |

---

## 2. Team Role & Fair Task Allocation

This split continues directly from Phase 1 & Phase 2 ownership so every member works on the layer they already know best, with balanced complexity across all four engineers.

| Member | Assigned Scope | Primary Deliverables | Complexity |
| :--- | :--- | :--- | :---: |
| **Ahmed** (Member 3) | **Database & Persistence on OpenShift** | `PVC`, `Secret` template, `Deployment` (Postgres 16), `Service` (`trackflow-db`) | ⭐⭐ (Medium) |
| **Mostafa** (Member 1) | **Backend Core, Secrets & S2I (Bonus 1)** | Backend `Deployment`, `Service` (`trackflow-backend`), `ConfigMap`, `Secret` + S2I `BuildConfig`/`ImageStream` | ⭐⭐⭐ (Medium-High) |
| **Moneer** (Member 2, Lead) | **Frontend, Public Route & Documentation** | Non-root Nginx fix, Frontend `Deployment`, `Service`, **Public `Route`**, `README.md` (`oc` CLI + K8s objects guide) | ⭐⭐⭐ (Medium-High) |
| **Rawan** (Member 4) | **OpenShift Pipeline (Bonus 2), CLI Script & QA** | Tekton `Pipeline` + `PipelineRun`, `openshift/deploy.sh`, E2E testing on public Route, Demo video packaging | ⭐⭐⭐ (Medium-High) |

---

## 3. Detailed Member Breakdown & Technical Notes

### 1. Ahmed (Member 3) — Database & Persistent Storage
* **Status:** **Zero blockers — start immediately.**
* **Blocks:** Mostafa (Backend needs `trackflow-db:5432` reachable).
* **Deliverables (`openshift/database/`):**
  * `pvc.yaml`: `PersistentVolumeClaim` (`1Gi`–`2Gi`, `ReadWriteOnce`) for PostgreSQL persistence.
  * `secret.yaml.example`: Template showing `db_password` / `POSTGRES_PASSWORD` (never commit real passwords; document `oc create secret generic db-secret ...`).
  * `deployment.yaml`:
    * Uses `docker.io/rawanashraf/trackflow-database:v1` (or OpenShift `postgresql` image).
    * **OpenShift SCC Note:** OpenShift runs pods with a random non-root UID. Set `PGDATA=/var/lib/postgresql/data/pgdata` so Postgres does not fail on lost+found/root ownership in the mounted PVC.
    * Add `readinessProbe` and `livenessProbe` using `pg_isready -U trackflow -d trackflow`.
  * `service.yaml`: `ClusterIP` Service named **`trackflow-db`** on port `5432`.

---

### 2. Mostafa (Member 1) — Backend API, Secrets & S2I (Bonus 1)
* **Status:** Can write YAML immediately; runtime verification depends on Ahmed's `trackflow-db` Service.
* **Blocks:** Moneer & Rawan (Frontend `/api/` proxy and E2E tests require `trackflow-backend:4000`).
* **Deliverables (`openshift/backend/` & `openshift/s2i/`):**
  * `configmap.yaml`: Non-sensitive env vars (`PORT=4000`, `NODE_ENV=production`).
  * `secret.yaml.example`: Instructions/template for `jwt_secret` and `DATABASE_URL` (`postgresql://trackflow:<password>@trackflow-db:5432/trackflow?schema=public`).
  * `deployment.yaml`:
    * Uses `docker.io/rawanashraf/trackflow-backend:v1` (already runs as non-root `USER node`, compatible with OpenShift SCC).
    * Mounts or injects `jwt_secret` and `db_password` / `DATABASE_URL` from OpenShift `Secret`.
    * Adds `readinessProbe` and `livenessProbe` on `GET /api/health` (port `4000`), plus `resources.requests` / `resources.limits`.
  * `service.yaml`: `ClusterIP` Service named **`trackflow-backend`** on port `4000` (must match `proxy_pass http://trackflow-backend:4000;` in `frontend/nginx.conf`).
  * **Bonus 1 (`openshift/s2i/`):**
    * Create an S2I `BuildConfig` + `ImageStream` (`nodejs` builder image targeting `backend/` context dir from GitHub) so the backend can be built and deployed directly from source via `oc new-app` / `oc start-build`.

---

### 3. Moneer (Member 2, Team Lead) — Frontend, Public Route & Docs
* **Status:** Can author manifests and non-root Nginx fix immediately; full proxy testing depends on Mostafa's `trackflow-backend`.
* **Deliverables (`openshift/frontend/` & `README.md`):**
  * **OpenShift SCC Compatibility Fix (`frontend/`):**
    * Standard `nginx:1.27-alpine` binds port `80` and writes PID/cache to root-owned paths, which fails under OpenShift's `restricted-v2` SCC.
    * Update `frontend/Containerfile` / `frontend/nginx.conf` (or use `nginxinc/nginx-unprivileged:1.27-alpine` listening on port **`8080`**) and push an updated image tag (e.g. `:v2` or `:openshift`) if needed.
  * `deployment.yaml`: Frontend `Deployment` with HTTP `readinessProbe`/`livenessProbe` on `/` (port `8080`) and resource limits.
  * `service.yaml`: `ClusterIP` Service `trackflow-frontend` (`port: 80`, `targetPort: 8080`).
  * `route.yaml`: **Public OpenShift `Route`** pointing to `trackflow-frontend` with `tls.termination: edge` (gives the public `https://...` URL required for submission).
  * `README.md` (Phase 3 section or `openshift/README.md`):
    * Prerequisites (`oc` CLI, OpenShift Sandbox / CRC / cluster access).
    * Step-by-step `oc` CLI commands (and equivalent OpenShift Web Console GUI steps).
    * Clear explanation of every K8s/OpenShift object used (`Deployment`, `Service`, `Route`, `PVC`, `Secret`, `ConfigMap`, `BuildConfig`, `ImageStream`, `Pipeline`).

---

### 4. Rawan (Member 4) — OpenShift Pipeline (Bonus 2), CLI Script & Final QA
* **Status:** Can draft Pipeline & CLI script in parallel; final run & demo recording happen once all services are up.
* **Deliverables (`openshift/pipeline/`, `openshift/deploy.sh`, Demo & Form):**
  * **Bonus 2 (`openshift/pipeline/`):**
    * Tekton `Pipeline` + `PipelineRun` (and any custom `Task` if needed) that clones the GitHub repo, builds/updates the image(s), and rolls out the `Deployment` via `oc`.
  * `openshift/deploy.sh`:
    * Single `oc` CLI script that checks `oc whoami`, creates/verifies Secrets, applies `database/` -> waits for rollout -> applies `backend/` -> waits for rollout -> applies `frontend/` + `route.yaml`, and prints the public Route URL (`oc get route trackflow-frontend -o jsonpath='{.spec.host}'`).
  * **Verification & Final Packaging:**
    * Run end-to-end smoke tests on the live public Route URL (Register, Login, Create Order, Courier Accept/Update, Admin Assign).
    * Record the **≤ 3-minute demo video** showing: `oc get all`, `oc get route`, live app in browser via the public Route URL, plus S2I and Pipeline runs.
    * Upload video to Google Drive and submit the form (`https://forms.gle/fLypiL6Hx1JBxTfX6`) with Route URL, Drive video link, and GitHub repo link.

---

## 4. Phased Sprint Roadmap

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ Step 1: Parallel Manifest Authoring (Zero Blockers)                        │
│   • Ahmed:  openshift/database/{pvc,deployment,service,secret.yaml.example} │
│   • Mostafa: openshift/backend/{configmap,deployment,service} + s2i/        │
│   • Moneer: non-root Nginx (port 8080) + openshift/frontend/{deploy,svc,route}│
│   • Rawan:  openshift/pipeline/ (Tekton) + openshift/deploy.sh draft        │
├─────────────────────────────────────────────────────────────────────────────┤
│ Step 2: Core OpenShift Deployment (DB ──▶ Backend ──▶ Frontend + Route)     │
│   • Ahmed deploys DB + verifies PVC & pg_isready                            │
│   • Mostafa deploys Backend + verifies /api/health & DB connection          │
│   • Moneer deploys Frontend + Route + verifies public URL loads & proxies   │
├─────────────────────────────────────────────────────────────────────────────┤
│ Step 3: Bonus Features (S2I & Pipeline)                                     │
│   • Mostafa verifies S2I BuildConfig builds & deploys backend from GitHub   │
│   • Rawan verifies Tekton PipelineRun completes end-to-end                  │
├─────────────────────────────────────────────────────────────────────────────┤
│ Step 4: Final QA, Docs & Submission                                         │
│   • Moneer finalizes README.md (oc CLI + GUI parity + K8s object reference) │
│   • Rawan records ≤ 3 min demo video, uploads to Drive, submits Google Form │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 5. Standardized OpenShift Naming (Must Match Across All YAMLs)

| Resource | Name | Port(s) | Notes |
| :--- | :--- | :--- | :--- |
| **Database Service** | `trackflow-db` | `5432` | Used in `DATABASE_URL` |
| **Backend Service** | `trackflow-backend` | `4000` | Matches `nginx.conf` `proxy_pass` |
| **Frontend Service** | `trackflow-frontend` | `80` → `8080` | Non-root Nginx container port `8080` |
| **Public Route** | `trackflow-frontend` | `443` (Edge TLS) | Exposes app publicly |
| **Secrets** | `db-secret`, `jwt-secret` | — | Created via `oc create secret`, never committed |
| **PVC** | `trackflow-pgdata` | — | Mounted to `/var/lib/postgresql/data` (`PGDATA` subdir) |

---

## 6. Target Repository Structure Addition

```text
RedHat-project/
├── openshift/
│   ├── database/
│   │   ├── pvc.yaml                  # Ahmed
│   │   ├── secret.yaml.example       # Ahmed
│   │   ├── deployment.yaml           # Ahmed
│   │   └── service.yaml              # Ahmed
│   ├── backend/
│   │   ├── configmap.yaml            # Mostafa
│   │   ├── secret.yaml.example       # Mostafa
│   │   ├── deployment.yaml           # Mostafa
│   │   └── service.yaml              # Mostafa
│   ├── frontend/
│   │   ├── deployment.yaml           # Moneer
│   │   ├── service.yaml              # Moneer
│   │   └── route.yaml                # Moneer (Public Route)
│   ├── s2i/                          # Mostafa (Bonus 1)
│   │   ├── imagestream.yaml
│   │   └── buildconfig.yaml
│   ├── pipeline/                     # Rawan (Bonus 2)
│   │   ├── pipeline.yaml
│   │   └── pipelinerun.yaml
│   └── deploy.sh                     # Rawan (oc CLI automation)
├── PHASE3_EXECUTION_PLAN.md
└── README.md                         # Updated by Moneer with Phase 3 guide
```
