# Ahmed — Phase 3 Database Deliverables & Team Hand-Off

**Owner:** Ahmed (Member 3)  
**Scope:** PostgreSQL Persistence & OpenShift Manifests (`openshift/database/*.yaml`)  
**Status:** Ready for Backend & `deploy.sh` integration (verified locally; awaiting live cluster `oc login` + `oc apply`)

---

## 1. Deliverables Summary (`openshift/database/`)

| File | Resource | Key Configuration |
| :--- | :--- | :--- |
| `openshift/database/pvc.yaml` | `PersistentVolumeClaim` (`trackflow-pgdata`) | `ReadWriteOnce`, `1Gi` storage request |
| `openshift/database/secret.yaml.example` | `Secret` template (`db-secret`) | Template with `db_password` key and `oc create secret generic db-secret` instructions (never commit real passwords) |
| `openshift/database/deployment.yaml` | `Deployment` (`trackflow-db`) | `docker.io/rawanashraf/trackflow-database:v1`, `strategy.type: Recreate`, `PGDATA=/var/lib/postgresql/data/pgdata`, `POSTGRES_PASSWORD` from `db-secret`, `pg_isready -U trackflow -d trackflow` readiness & liveness probes, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]` |
| `openshift/database/service.yaml` | `Service` (`trackflow-db`) | `ClusterIP` on port `5432` (`targetPort: postgres`) |
| `.gitignore` | Git ignore rule | Added `openshift/**/secret.yaml` to prevent accidental commits of local secret files |

---

## 2. Verification Summary

- **YAML Syntax Validation:** Passed (`yaml.safe_load` on all files in `openshift/database/`).
- **Docker Hub Registry Check:** Verified `docker.io/rawanashraf/trackflow-database:v1` is public (`116238019` bytes) — no Docker Hub re-push required.
- **OpenShift `restricted-v2` SCC Local Simulation (Podman):**
  - Ran `docker.io/rawanashraf/trackflow-database:v1` with `--user 10001:0`, `--cap-drop=ALL`, `--security-opt=no-new-privileges`, `PGDATA=/var/lib/postgresql/data/pgdata`, and a group-0 writable mount (`0775`).
  - `01-schema.sql` and `02-seed.sql` executed cleanly (`INSERT 0 3`).
  - `pg_isready -U trackflow -d trackflow` returned `/run/postgresql:5432 - accepting connections`.
  - `psql -U trackflow -d trackflow -c '\dt'` listed `Order`, `OrderStatusHistory`, and `User` owned by `trackflow`.
- **Pending Cluster Step:** `oc` CLI (`v4.19.10`) is installed locally, but `oc apply` against the live OpenShift cluster has not been executed yet (`oc login` required first).

---

## 3. Standardized Connection Contract

All downstream manifests (`openshift/backend/` and `openshift/deploy.sh`) should use these exact values:

| Setting | Value |
| :--- | :--- |
| **Service DNS** | `trackflow-db` |
| **Port** | `5432` |
| **Database Name** | `trackflow` |
| **Database User** | `trackflow` |
| **Secret Name** | `db-secret` |
| **Secret Key** | `db_password` |
| **PVC Name** | `trackflow-pgdata` |

---

## 4. Hand-Off Notes for Mostafa (Backend — `openshift/backend/`)

- Construct or inject `DATABASE_URL` pointing to `trackflow-db:5432`:
  ```text
  postgresql://trackflow:<db_password>@trackflow-db:5432/trackflow?schema=public
  ```
- Read the database password from the existing `db-secret` (`key: db_password`) so the Database and Backend pods always stay in sync.
- The PostgreSQL container automatically initializes the schema (`User`, `Order`, `OrderStatusHistory`) and seeds the three demo accounts (`admin@trackflow.local`, `courier@trackflow.local`, `user@trackflow.local`) on first boot against an empty PVC.

---

## 5. Hand-Off Notes for Rawan (`openshift/deploy.sh` & Pipeline)

Deploy in dependency order so `db-secret` and `trackflow-db` are ready before the Backend starts:

```bash
# 1. Create required database secret (if not already present)
oc create secret generic db-secret --from-literal=db_password='<DB_PASSWORD>'

# 2. Apply database manifests (.yaml.example is ignored by oc apply)
oc apply -f openshift/database/

# 3. Wait for PostgreSQL Deployment rollout before applying backend/
oc rollout status deployment/trackflow-db

# 4. Optional readiness & schema verification
oc get pvc trackflow-pgdata
oc exec deploy/trackflow-db -- pg_isready -U trackflow -d trackflow
oc exec deploy/trackflow-db -- psql -U trackflow -d trackflow -c '\dt'
```
