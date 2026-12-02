# QuickTill

QuickTill is a simple web-based checkout application built for the Group 6 Cloud & DevOps Bootcamp capstone project.

The application allows users to browse products, add items to a shopping basket, adjust quantities, view the order total, and simulate checkout.

QuickTill is used to demonstrate cloud deployment, CI/CD automation, blue-green deployment, health checks, and rollback using Microsoft Azure.

## Technologies Used

### Frontend
- React
- Vite
- JavaScript
- CSS

### Backend
- Node.js
- Express.js

### Cloud & DevOps
- Docker
- Docker Compose
- GitHub Actions
- Docker Hub
- Microsoft Azure App Service
- Azure deployment slots

## Project Structure

```text
QuickTill/
├── frontend/                 # React + Vite application
├── backend/                  # Express API
├── scripts/                  # Health checks and utilities
├── .github/
│   └── workflows/            # CI/CD and rollback workflows
├── docker-compose.yml
└── README.md
```

## Prerequisites

Before running the application locally, install:

- Node.js (LTS recommended)
- npm
- Git

Docker Desktop is required to run the application using Docker Compose.

## Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/Onifaith22/QuickTill.git
cd QuickTill
```

### 2. Set up the backend

```bash
cd backend
npm install
node server.js
```

The API runs at:

`http://localhost:5000`

### 3. Set up the frontend

Open a second terminal from the project root:

```bash
cd frontend
npm install
npm run dev
```

Open the application at:

`http://localhost:5173`

Keep both the frontend and backend running while using the application.

### Running with Docker Compose

From the project root:

```bash
docker compose up -d --build
```

The application will be available at:

- Frontend: `http://localhost:8080`
- Backend: `http://localhost:5000`

To stop the containers:

```bash
docker compose down
```

## API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| GET | `/health` | Checks API health |
| GET | `/version` | Returns the backend version |
| GET | `/api/products` | Returns the product catalogue |
| POST | `/api/checkout` | Validates a basket and calculates the order total |

## Checkout

QuickTill currently supports simulated checkout.

The backend validates the submitted basket, checks product names and quantities, and calculates the order total.

No real payment processing or database integration is currently implemented.

## Azure Cloud Architecture

QuickTill is deployed using Microsoft Azure App Service with deployment slots to demonstrate blue-green deployment.

### Azure resources

The project uses Azure App Service web apps for the frontend and backend.

Each application has two deployment slots:

- Production (Blue) – serves the live application.
- Staging (Green) – receives and validates the new release before it becomes live.

The backend and frontend are deployed separately:

- Backend App Service: `app-quicktill-ioprww`
- Frontend App Service: `app-quicktill-web-ioprww`

The resources are hosted in the Azure resource group:

`rg-quicktill`

### Blue-green deployment

Blue-green deployment allows a new version to be prepared in the staging slot while the current production version continues serving users.

Once the staging release passes its health checks, Azure swaps the staging and production slots.

This reduces deployment downtime and allows the previous production version to remain available in the other slot for rollback.

### Application URLs

- Production frontend: https://app-quicktill-web-ioprww.azurewebsites.net
- Staging frontend: https://app-quicktill-web-ioprww-staging.azurewebsites.net
- Production backend: https://app-quicktill-ioprww.azurewebsites.net/
- Staging backend: https://app-quicktill-ioprww-staging.azurewebsites.net/

## CI/CD Pipeline

GitHub Actions automates the build, testing, deployment, and release process.

### Continuous Integration (CI)

The CI workflow runs on pushes to `main` and pull requests.

It:
1. Installs frontend dependencies.
2. Runs linting and builds the frontend.
3. Builds and starts the application using Docker Compose.
4. Runs basic smoke tests to confirm that the frontend and backend containers are responding.

### Continuous Deployment (CD)

After CI succeeds on `main`, the CD workflow:

1. Builds and pushes the frontend and backend Docker images to Docker Hub.
2. Deploys the new images to the Azure App Service staging slots (Green).
3. Waits for both staging applications to report the expected build version.
4. Runs the full health gate against staging, including product catalogue comparison and checkout validation for every product.
5. Stops the deployment if staging validation fails. Production remains untouched.
6. Swaps the staging slots into production (Blue) if all checks pass.
7. Runs the production health gate and automatically swaps back if validation fails.

This separation ensures that basic container checks happen in CI, while full release validation happens in the Azure staging environment before production deployment.

The backend `/version` endpoint and frontend `/version.txt` identify the deployed build.

## Health Checks

The health-check script is located at:

`scripts/health-check.sh`

The full health gate verifies that:

- The backend health endpoint reports healthy.
- The backend version endpoint responds.
- The frontend is available.
- Empty baskets are rejected.
- The frontend and backend product catalogues match, including prices.
- Checkout works for every product.

These checks help prevent releases with missing products, incorrect prices, or checkout errors from reaching production.

## Rollback

Rollback restores a previously working release if a deployment causes problems.

### Automatic rollback

If the production health check fails immediately after a slot swap, the CD workflow automatically swaps the slots back.

### Manual rollback

To run a manual rollback:

1. Open the repository's GitHub Actions tab.
2. Select the `Rollback` workflow.
3. Select `Run workflow`.

The workflow swaps the staging and production slots and checks the restored application.

Run the rollback workflow only once per failed deployment. Running it again swaps the slots in the opposite direction.

## Configuration and Secrets

The GitHub Actions workflows require the following repository configuration:

- Repository variable: `DOCKERHUB_USERNAME`
- Repository secret: `DOCKERHUB_TOKEN`
- Repository secret: `AZURE_CREDENTIALS`

`AZURE_CREDENTIALS` contains the Azure service principal credentials used by GitHub Actions to deploy the application and swap deployment slots.

The service principal is scoped to the QuickTill resource group and uses the Website Contributor role.

## Contributing

Team members are welcome to explore, test, and suggest improvements to QuickTill.

1. Fork the repository or create a branch.
2. Make changes on your own branch.
3. Test changes locally.
4. Submit a pull request for review.

The main repository is maintained centrally to keep the project consistent.

## Project Context

QuickTill is the application used by Group 6 for the Zero-Downtime Blue-Green Deployment capstone project.

The project demonstrates how a web application can be containerized, tested through CI/CD, deployed to Azure staging, validated before release, and rolled back if a deployment fails.