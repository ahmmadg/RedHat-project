# Mostafa — Phase 3 Backend & S2I Deliverables & Team Hand-Off

**Owner:** Mostafa (Member 1)  
**Scope:** Backend OpenShift Manifests (`openshift/backend/*.yaml`), Bonus 1 S2I (`openshift/s2i/*.yaml`), and S2I Prisma Build Hook (`backend/package.json`)  
**Status:** Verified on live OpenShift cluster (`db` + `backend` + `frontend` + `Route` + S2I builds); ready to merge `Mostafa` → `main`

---

## 1. Deliverables Summary

| File | Resource / Change | Key Configuration |
| :--- | :--- | :--- |
| `openshift/backend/configmap.yaml` | `ConfigMap` (`trackflow-backend-config`) | `NODE_ENV=production`, `PORT=4000` |
| `openshift/backend/secret.yaml.example` | `Secret` template (`jwt-secret`) | Template + `oc create secret generic jwt-secret` instructions (`jwt_secret` key; never commit real secrets) |
| `openshift/backend/deployment.yaml` | `Deployment` (`trackflow-backend`) | `docker.io/rawanashraf/trackflow-backend:v1`, `trackflow-backend-config`, `JWT_SECRET` from `jwt-secret`, `DB_PASSWORD` from Ahmed's `db-secret` composing `DATABASE_URL`, `/api/health` readiness & liveness probes, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]` |
| `openshift/backend/service.yaml` | `Service` (`trackflow-backend`) | `ClusterIP` on port `4000` (`targetPort: http`) |
| `openshift/s2i/imagestream.yaml` | `ImageStream` (`trackflow-backend-s2i`) | `lookupPolicy.local: true` so deployments can resolve `trackflow-backend-s2i:latest` locally |
| `openshift/s2i/buildconfig.yaml` | `BuildConfig` (`trackflow-backend-s2i`) | `sourceStrategy` with `openshift/nodejs:22-ubi9`, `contextDir: backend`, `NPM_CONFIG_PRODUCTION=false`, `ref: main` |
| `backend/package.json` | `postinstall` script | Runs `npx prisma generate` during S2I `npm install` when `prisma` CLI is present |

---

## 2. Verification Summary

- **Merged `origin/ahmed-phase-3` into `Mostafa`:** Integrated `openshift/database/` and `openshift/frontend/` manifests and verified `AHMED_PHASE3_HANDOFF.md` contract.
- **Full 3-Tier OpenShift Deployment Verified:**
  - Deployed `db-secret` + `jwt-secret`, `openshift/database/`, `openshift/backend/`, and `openshift/frontend/` on OpenShift Developer Sandbox.
  - Verified **Register** and **Login** end-to-end through the public `Route` URL (`trackflow-frontend` → `trackflow-backend:4000` → `trackflow-db:5432`).
- **Bonus 1 (S2I) Verified:**
  - Confirmed `nodejs:22-ubi9` exists in `openshift` namespace (`oc get is nodejs -n openshift`).
  - Tested `openshift/s2i/` against `Mostafa` branch (`trackflow-backend-s2i-1` and `trackflow-backend-s2i-2` both completed with status `Complete`).
  - **Switched `spec.source.git.ref` back to `main`** in `openshift/s2i/buildconfig.yaml` so `main` is used once `Mostafa` is merged.

---

## 3. Standardized Backend Contract

| Setting | Value |
| :--- | :--- |
| **Service DNS** | `trackflow-backend` |
| **Port** | `4000` |
| **Health Endpoint** | `GET /api/health` |
| **ConfigMap Name** | `trackflow-backend-config` |
| **Secret Names** | `jwt-secret` (`jwt_secret`) + `db-secret` (`db_password`, from `openshift/database/`) |
| **S2I ImageStream** | `trackflow-backend-s2i:latest` |

---

## 4. Hand-Off Notes for Moneer & Rawan

1. **Merge `Mostafa` → `main` before running S2I with `ref: main`:**
   - `openshift/s2i/buildconfig.yaml` now points to `ref: main`. Merge `Mostafa` into `main` so S2I picks up `backend/package.json` (`postinstall` Prisma hook) and `openshift/`.
2. **For Moneer (`openshift/frontend/` & `README.md`):**
   - `trackflow-backend` Service on port `4000` matches `proxy_pass http://trackflow-backend:4000;` in `frontend/nginx.conf` and has been verified live via the public `Route`.
3. **For Rawan (`openshift/deploy.sh` & `openshift/pipeline/`):**
   - Deploy order:
     ```bash
     # 1. Create required secrets (if not already present)
     oc create secret generic db-secret --from-literal=db_password='<DB_PASSWORD>'
     oc create secret generic jwt-secret --from-literal=jwt_secret='<JWT_SECRET>'

     # 2. Database first
     oc apply -f openshift/database/
     oc rollout status deployment/trackflow-db

     # 3. Backend second
     oc apply -f openshift/backend/
     oc rollout status deployment/trackflow-backend

     # 4. Frontend + Route last (Nginx requires trackflow-backend DNS at startup)
     oc apply -f openshift/frontend/
     oc rollout status deployment/trackflow-frontend

     # 5. Bonus 1: S2I (ConfigChange trigger automatically starts build #1 on apply)
     oc apply -f openshift/s2i/
     ```
   - **Note on S2I triggers:** Because `BuildConfig` includes `type: ConfigChange`, `oc apply -f openshift/s2i/` automatically starts build `-1`. Running `oc start-build` immediately after `oc apply` queues `-2` behind `-1` (`runPolicy: Serial`). If `deploy.sh` checks S2I status, either stream `oc logs build/trackflow-backend-s2i-1 -f` or wait before triggering another build.
