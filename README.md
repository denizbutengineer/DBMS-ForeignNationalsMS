# Foreign Nationals Management System (FNMS)

A web-based Foreign Nationals Management System developed as a Database Management Systems (DBMS) course project at Dokuz Eylül University.

## 🌐 Live Demo

**Application URL:** https://fnms-demo.tailaf73c3.ts.net/

The application is accessible through a standard web browser. Visitors do not need to install Node.js, PostgreSQL, Tailscale, or any other development tools.

**Demo Availability:** The application is currently self-hosted on a Windows computer using Tailscale Funnel. The website is accessible while the host computer, PostgreSQL database, and application server are running and connected to the internet. It is an academic demonstration environment, not a guaranteed 24/7 production service.

Access to application features requires a valid staff account. Do not share administrator credentials publicly.

## Project Overview

FNMS provides a centralized web interface for managing foreign national records and related administrative operations.

The system covers personal records, travel documents, border movements, visas and permits, restrictions, residency information, system users, and SQL query activity.

The project combines a relational database design with a web application built using the PERN technology stack.

## Technology Stack

| Component | Technology |
|---|---|
| Operating System / Development Environment | Windows |
| Database | PostgreSQL |
| Backend | Node.js, Express.js |
| Frontend | React |
| Frontend Build Tool | Vite |
| Database Driver | node-postgres (`pg`) |
| API Communication | REST API |
| Public Access | Tailscale Funnel |
| Version Control | Git and GitHub |

**Architecture:** Windows + PERN (PostgreSQL, Express.js, React, Node.js).

Vite is used for frontend development and production builds. The production application serves the compiled React files through the Express backend.

## Main Features

### Dashboard
- Overview of system statistics.
- Foreign national and travel document summaries.
- Border movement statistics.
- Recent system activity.

### Foreign Nationals
- Create and view foreign national records.
- Search and filter records.
- Update personal information.
- Manage nationality and other record details.

### Travel Documents
- Manage passport and travel document records.
- View document validity and status information.
- Search and filter document records.

### Travel Records
- View border movement records.
- Register entry and exit operations through dedicated API workflows.
- Maintain border movement history.

### Visas and Permits
- Manage visa and permit records.
- Track validity periods and statuses.
- View related foreign national information.

### Restrictions
- View and manage travel restriction information.
- Review restriction decisions and relevant details.

### Residency
- Manage residency periods and address information.
- View residency records associated with foreign nationals.

### System Users
- Manage staff accounts.
- Apply role-based access restrictions.
- Support administrative user management.

### SQL Query Logs
- Review application database activity.
- View recorded SQL query information.
- Restrict access to authorized administrators.

## User Roles

The database defines the following staff roles:

- Admin
- Border Police
- Migration Officer
- Official

Application operations are subject to authentication and role-based authorization.

## Database Architecture

The database is organized into separate schemas:

- `entity`: Main entity tables.
- `relation`: Relationship tables.
- `app_internal`: Application-related data.
- `api_internal`: Database API functions, procedures, and views.

The database includes relational constraints, indexes, triggers, views, stored procedures, and cascading relationships.

The development database includes synthetic demonstration records. Real personal data must not be used in the public demonstration environment.

## Application Architecture

The production architecture follows a Windows-based PERN deployment model:

```text
Web Browser
    |
    | HTTPS
    v
Tailscale Funnel
    |
    v
Windows Host
    |
    +-- Express.js / Node.js
    |       |
    |       +-- REST API
    |       +-- Authentication
    |       +-- Authorization
    |       +-- Application Services
    |
    +-- React Production Build
    |
    +-- PostgreSQL
```

In production mode, the Express application serves the compiled React frontend and handles API requests through the same application origin.

The hosting computer runs the application components. Remote users only need a web browser.

## Repository Structure

```text
DBMS-ForeignNationalsMS/
|
+-- Frontend/
|   +-- public/
|   +-- src/
|   |   +-- assets/
|   |   +-- components/
|   |   +-- hooks/
|   |   +-- pages/
|   |   +-- services/
|   +-- package.json
|
+-- Backend/
|   +-- scripts/
|   +-- src/
|   |   +-- config/
|   |   +-- controllers/
|   |   +-- middleware/
|   |   +-- routes/
|   |   +-- services/
|   |   +-- utils/
|   +-- test/
|   +-- package.json
|
+-- database/
|   +-- migrations/
|   +-- queries/
|   +-- schema/
|   +-- seeds/
|   +-- backups/
|
+-- docs/
|   +-- diagrams/
|   +-- screenshots/
|   +-- technical/
|
+-- Tools/
+-- DBMS_ToolsPackage/
+-- README.md
```

## Development Environment

The application is developed and tested on Windows.

### Prerequisites

- Windows
- Node.js and npm
- PostgreSQL
- Git
- A code editor such as Visual Studio Code

### Backend Setup

Install backend dependencies:

```powershell
cd Backend
npm install
```

Configure the local environment using `Backend/.env.example` as a reference.

Start the backend in development mode:

```powershell
npm run dev
```

### Frontend Setup

Install frontend dependencies:

```powershell
cd Frontend
npm install
```

Start the Vite development server:

```powershell
npm run dev
```

### Production Build

Generate the React production build:

```powershell
npm run build
```

Start the Express application in production mode from the repository root:

```powershell
$env:NODE_ENV = "production"
npm.cmd --prefix Backend start
```

When the production configuration is active, Express serves the compiled frontend files and the REST API.

## Environment Configuration

Backend environment variables are documented in:

```text
Backend/.env.example
```

Frontend environment variables are documented in:

```text
Frontend/.env.example
```

Important backend configuration values include:

- `DB_HOST`
- `DB_PORT`
- `DB_NAME`
- `DB_USER`
- `DB_PASSWORD`
- `DB_SSL`
- `SESSION_SECRET`
- `SESSION_COOKIE_NAME`
- `SESSION_TTL_SECONDS`

Frontend API configuration:

```env
VITE_API_BASE_URL=/api
```

Never commit actual `.env` files, database passwords, session secrets, or other credentials to GitHub.

## Testing and Validation

Backend tests:

```powershell
npm.cmd --prefix Backend test
```

Frontend lint:

```powershell
npm.cmd --prefix Frontend run lint
```

Frontend production build:

```powershell
npm.cmd --prefix Frontend run build
```

The development process includes validation of API operations, authentication utilities, session handling, database-related validation rules, and frontend compilation.

## Deployment and Accessibility

The current demonstration environment uses:

- A Windows host computer.
- PostgreSQL running locally.
- Node.js and Express serving the application.
- React production build.
- Tailscale Funnel providing public HTTPS access.

The live demo is:

https://fnms-demo.tailaf73c3.ts.net/

The current hosting configuration depends on the availability of the host computer and its internet connection. A permanent independent hosting environment would require migration to an always-on Windows Server or Windows VPS.

No additional software installation is required on client computers.

## Security Considerations

- Authentication is required for protected application operations.
- Role-based authorization is enforced by the backend.
- Database credentials and session secrets must remain outside version control.
- PostgreSQL must not be exposed directly to the public internet.
- Only synthetic demonstration data should be used in the publicly accessible environment.
- Administrative credentials must not be published in the repository.

## Project Status

The project includes the relational database implementation, React frontend, Express backend, authentication mechanisms, operational modules, and automated backend tests.

The current deployment is intended for academic demonstration and evaluation. Further deployment hardening and long-term hosting configuration may be required before use as a permanent public service.

## Academic Context

**Course:** Database Management Systems

**Institution:** Dokuz Eylül University

**Project:** Foreign Nationals Management System (FNMS)

**Repository:** [DBMS-ForeignNationalsMS](https://github.com/cerayarda01/DBMS-ForeignNationalsMS)

**Live Demo** https://fnms-demo.tailaf73c3.ts.net/
