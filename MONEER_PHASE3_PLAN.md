# Moneer — Phase 3 Implementation Plan (Frontend, Public Route & Docs)

**Owner:** Moneer (Member 2, Team Lead)  
**Scope:** OpenShift Frontend compatibility, `openshift/frontend/` manifests (`Deployment`, `Service`, public `Route`), and Phase 3 documentation (`README.md`).

---

## Phase 1: Fix Existing Issues & OpenShift Compatibility Prep
*Goal: Make the frontend container image run cleanly under OpenShift's `restricted-v2` SCC (arbitrary non-root UID) without breaking local Podman Compose.*

### Step 1.1 — Switch Frontend Nginx to Unprivileged Non-Root (`8080`)
- **File:** `frontend/Containerfile`
- **Change:** Replace `docker.io/library/nginx:1.27-alpine` with `docker.io/nginxinc/nginx-unprivileged:1.27-alpine` and change `EXPOSE 80` → `EXPOSE 8080`.
- **Why:** OpenShift assigns an arbitrary non-root UID to pods, so root-only `nginx:1.27-alpine` binding port `80` fails with `Permission denied`.

### Step 1.2 — Update Nginx Listen Port & Keep Proxy Config Compatible
- **File:** `frontend/nginx.conf`
- **Change:** Update `listen 80;` → `listen 8080;`.
- **Verify:** Keep `proxy_pass http://trackflow-backend:4000;` (matches Mostafa's OpenShift Service name `trackflow-backend`) and `VITE_API_URL=/api` (same-origin through the public `Route`, avoiding CORS issues).
- **Note:** Because Nginx resolves `trackflow-backend` at startup, the `trackflow-backend` OpenShift `Service` must exist before the frontend pod starts (enforced by deployment order in `openshift/deploy.sh`).

### Step 1.3 — Keep `compose.yaml` in Sync
- **File:** `compose.yaml`
- **Change:** Update frontend port mapping from `"127.0.0.1:5173:80"` → `"127.0.0.1:5173:8080"` so Phase 2 Compose continues working after the port change.

### Step 1.4 — Local Non-Root Verification & Image Push
- Build locally with Podman and run with `--user 1000890000:0` to simulate OpenShift's arbitrary UID:
  ```bash
  podman build -t trackflow-frontend:openshift ./frontend
  podman run --rm -p 8080:8080 --user 1000890000:0 trackflow-frontend:openshift
  ```
- Tag and push the OpenShift-compatible image to Docker Hub (e.g., `docker.io/rawanashraf/trackflow-frontend:v2` or your own Docker Hub repo) for `openshift/frontend/deployment.yaml`.

---

## Phase 2: New OpenShift Deliverables (`openshift/frontend/` & Docs)
*Goal: Deploy the frontend on OpenShift, expose it via a public HTTPS `Route`, and document the `oc` CLI + K8s objects.*

### Step 2.1 — Frontend Deployment (`openshift/frontend/deployment.yaml`)
- `Deployment` running the non-root frontend image on `containerPort: 8080`.
- Configure `readinessProbe` and `livenessProbe` (`httpGet` on `/` port `8080`).
- Configure `resources.requests` and `resources.limits` (CPU/memory).

### Step 2.2 — Frontend Service (`openshift/frontend/service.yaml`)
- `ClusterIP` Service named `trackflow-frontend` mapping `port: 80` → `targetPort: 8080`.

### Step 2.3 — Public OpenShift Route (`openshift/frontend/route.yaml`)
- `Route` (`route.openshift.io/v1`) targeting `trackflow-frontend` on `targetPort: 8080`.
- Enable `tls.termination: edge` and `insecureEdgeTerminationPolicy: Redirect` to expose the public `https://...` URL.

### Step 2.4 — Deploy & Verify on OpenShift (`oc` CLI)
- Apply manifests:
  ```bash
  oc apply -f openshift/frontend/
  ```
- Verify pods, service, and public Route URL:
  ```bash
  oc get pods -l app=trackflow-frontend
  oc get svc trackflow-frontend
  oc get route trackflow-frontend -o jsonpath='{.spec.host}{"\n"}'
  ```
- Open the Route URL in a browser to verify the React UI loads over HTTPS; once Mostafa's `trackflow-backend` Service is up, verify `/api/health` and full login/order flows.

### Step 2.5 — Update Documentation (`README.md`)
- Add a **Phase 3 (OpenShift)** section covering:
  - Required tools (`oc` CLI, OpenShift Developer Sandbox / cluster).
  - Step-by-step `oc` CLI deployment commands (and equivalent OpenShift Web Console GUI steps).
  - Clear explanation of every K8s/OpenShift object used (`Deployment`, `Service`, `Route`, `PVC`, `Secret`, `ConfigMap`, `BuildConfig`, `ImageStream`, `Pipeline`).
