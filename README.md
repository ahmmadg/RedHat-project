## Project Structure

```text
backend/
├── prisma/
│   └── schema.prisma
│
├── src/
│   ├── domain/                         # Core business rules
│   │   ├── entities/                   # Core domain entities
│   │   ├── enums/                      # Domain enumerations
│   │   ├── errors/                     # Domain-specific errors
│   │   └── repositories/                # Repository contracts
│   │
│   ├── application/                    # Application use cases
│   │   ├── use-cases/                  # Business operations
│   │   ├── services/                   # Application services
│   │   ├── dto/                        # Data transfer objects
│   │   └── interfaces/                 # Application abstractions
│   │
│   ├── infrastructure/                 # External technology implementations
│   │   ├── database/
│   │   │   ├── prisma/                 # Prisma client and database access
│   │   │   └── repositories/            # Repository implementations
│   │   ├── auth/                       # JWT and password utilities
│   │   └── config/                     # Environment configuration
│   │
│   ├── presentation/                   # HTTP API layer
│   │   ├── routes/                     # Express route definitions
│   │   ├── controllers/                # HTTP request/response handling
│   │   ├── middleware/                 # Authentication and authorization
│   │   └── validators/                 # Request validation
│   │
│   ├── app.js                          # Express application setup
│   └── server.js                       # Server entry point
│
├── .env.example
├── .gitignore
├── package.json
└── README.md
```

## Architecture Overview

The backend is organized around four architectural layers, separating business rules from application workflows, infrastructure concerns, and HTTP delivery.

### 1. Domain

Contains the core business concepts and rules. It should remain independent of Express, Prisma, and other external frameworks.

### 2. Application

Coordinates application use cases, such as registering users, authenticating users, creating shipments, and assigning deliveries. It depends on domain abstractions rather than infrastructure implementations.

### 3. Infrastructure

Implements technical details, including Prisma database access, repository implementations, password hashing, and JWT-related utilities.

### 4. Presentation

Exposes the application through an HTTP API using Express. Routes map endpoints, middleware handles cross-cutting HTTP concerns, and controllers invoke application use cases.

## Dependency Direction

Dependencies should point inward toward the Domain layer.

```text
Presentation ──► Application ──► Domain
Infrastructure ──► Application / Domain
```

The Domain layer does not depend on the other layers. Application code should not directly depend on Express or Prisma-specific implementations. Infrastructure implements the abstractions required by the inner layers.

## Request Flow

```text
HTTP Request
     ↓
Presentation (Express Routes & Middleware)
     ↓
Controllers
     ↓
Application Use Cases
     ↓
Domain Rules
     ↓
Repository Abstraction
     ↑
Infrastructure (Prisma Repository)
     ↓
PostgreSQL
```

The application invokes repository abstractions, while Infrastructure provides their concrete implementations using Prisma. This keeps persistence details outside the core business logic.

## Design Goals

- Separation of concerns across architectural layers.
- Business rules independent of frameworks and database technology.
- Testable application use cases.
- Replaceable infrastructure implementations.
- Centralized authentication and authorization.
- Extensible design for shipment tracking, courier operations, and administration.


```text

frontend/
├── public/                         # Static assets served directly without bundling
│
├── src/
│   ├── app/                        # Application core setup & router
│   │   └── router.jsx              # Central router configuration with route guards
│   │
│   ├── assets/                     # Static media, SVG icons, and illustrations
│   │   ├── hero.png                # Hero illustration
│   │   ├── react.svg
│   │   └── vite.svg
│   │
│   ├── components/                 # Shared, reusable presentation components
│   │   ├── layout/                 # Structural app-shell layouts
│   │   │   └── Navbar.jsx          # Top navigation bar with user profile & role badges
│   │   └── ui/                     # Design-system primitive UI elements
│   │       ├── Badge.jsx           # Status & role indicators
│   │       ├── Button.jsx          # Interactive button variants (primary, outline, ghost)
│   │       ├── Card.jsx            # Surface containers & stat cards
│   │       ├── Icons.jsx           # SVG iconography library
│   │       └── Input.jsx           # Text inputs, forms, and validation wrappers
│   │
│   ├── contexts/                   # Global React Context providers
│   │   └── AuthContext.jsx         # User session, JWT state, login/logout actions
│   │
│   ├── features/                   # Feature-based domain modules
│   │   └── auth/                   # Authentication & user workflow feature
│   │       ├── pages/              # View pages associated with authentication & role views
│   │       │   ├── DashboardPage.jsx # Dynamic role-based dashboard (Customer, Courier, Admin)
│   │       │   ├── LoginPage.jsx     # User login form & credentials authentication
│   │       │   └── RegisterPage.jsx  # New user onboarding & account creation
│   │       └── services/           # Feature-specific network requests
│   │           └── auth-service.js   # Login and registration API calls
│   │
│   ├── routes/                     # Routing middleware and route guard components
│   │   ├── ProtectedRoute.jsx      # Authentication guard (redirects unauthenticated users)
│   │   └── RoleRoute.jsx           # Authorization guard (validates user roles like ADMIN, COURIER)
│   │
│   ├── services/                   # Application-wide infrastructure services
│   │   └── api-client.js           # Central Axios instance with token interceptors
│   │
│   ├── theme/                      # Styling architecture & design tokens
│   │   └── theme.css               # Logistics theme system (colors, typography, cards, badges)
│   │
│   ├── utils/                      # Shared helper functions and formatters
│   │
│   ├── App.css                     # Root application styling
│   ├── App.jsx                     # Root component rendering AppRouter
│   ├── index.css                   # Global CSS imports & body resets
│   └── main.jsx                    # Application entry point (ReactDOM root mount)
│
├── .env                            # Environment configuration (VITE_API_URL)
├── .gitignore                      # Git ignored files & directories
├── eslint.config.js                # ESLint flat configuration
├── index.html                      # HTML template entry point
├── package.json                    # Project dependencies and script definitions
└── vite.config.js                  # Vite configuration with React plugin
```


---

## Phase 3: OpenShift Deployment Guide

### Prerequisites & Required Tools
- **OpenShift CLI (`oc`)** logged into your OpenShift cluster / Developer Sandbox:
  ```bash
  oc login --token=<YOUR_TOKEN> --server=<YOUR_CLUSTER_API_URL>
  ```
- **Podman** (for building/pushing images if updating container images).
- **Container Images:** Ensure the non-root frontend image (`docker.io/rawanashraf/trackflow-frontend:v2`, built from `frontend/Containerfile` on port `8080`) and backend/database images are pushed and public.

### Deploy Using `oc` CLI
Deploy in dependency order so `trackflow-db` and `trackflow-backend` Services exist before `trackflow-frontend` starts:

```bash
# 1. Create required secrets (never commit real secrets to Git)
oc create secret generic db-secret --from-literal=db_password='<DB_PASSWORD>'
oc create secret generic jwt-secret --from-literal=jwt_secret='<JWT_SECRET>'

# 2. Deploy Database, then Backend, then Frontend + Public Route
oc apply -f openshift/database/
oc apply -f openshift/backend/
oc apply -f openshift/frontend/

# 3. Verify pods, services, and get the public Route URL
oc get pods
oc get svc
oc get route trackflow-frontend -o jsonpath='https://{.spec.host}{"\n"}'
```

### OpenShift Web Console (GUI) Parity
Every YAML manifest above maps directly to the OpenShift **Developer** / **Administrator** console:
- **`+Add` → `Container images` / `Import YAML`:** Creates the `Deployment` and `Service` (same as `oc apply -f openshift/frontend/deployment.yaml` and `service.yaml`).
- **`Networking` → `Routes` → `Create Route`:** Exposes `trackflow-frontend` on port `8080` with **Edge TLS** termination and HTTP→HTTPS redirect (same as `oc apply -f openshift/frontend/route.yaml`).

### Kubernetes & OpenShift Objects Used
| Object | Kind / API | Purpose |
| :--- | :--- | :--- |
| **Deployment** | `apps/v1` | Manages ReplicaSet & Pod lifecycle, rolling updates, health probes (`readinessProbe`/`livenessProbe`), and resource limits. |
| **Service** | `v1` (`ClusterIP`) | Provides stable internal DNS (`trackflow-db:5432`, `trackflow-backend:4000`, `trackflow-frontend:80`) inside the cluster. |
| **Route** | `route.openshift.io/v1` | OpenShift-native ingress exposing `trackflow-frontend` to the internet over HTTPS (`tls.termination: edge`). |
| **PersistentVolumeClaim** | `v1` | Requests persistent storage (`trackflow-pgdata`) so PostgreSQL data survives pod restarts. |
| **Secret** | `v1` | Stores sensitive credentials (`db_password`, `jwt_secret`) outside container images and Git. |
| **ConfigMap** | `v1` | Stores non-sensitive configuration (`PORT=4000`, `NODE_ENV=production`). |
| **BuildConfig & ImageStream** | `build.openshift.io/v1` / `image.openshift.io/v1` | *(Bonus 1 — S2I)* Builds the application directly from GitHub source inside OpenShift. |
| **Pipeline & PipelineRun** | `tekton.dev/v1` | *(Bonus 2 — OpenShift Pipelines)* Automates clone, build, and `oc apply` rollout steps. |
