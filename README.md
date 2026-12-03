# Foreign Nationals Management System

A database-driven web application for managing foreign nationals, travel documents, border entry and exit records, visas, permits, restrictions, and residency information.

## Technology Stack

- Frontend: React + Vite
- Programming Language: JavaScript
- Backend: Node.js + Express
- Database: PostgreSQL
- Database Driver: node-postgres (pg)
- Database Hosting: Neon
- Deployment: Render

## Repository Structure

```text
DBMS-ForeignNationalsMS/
|
|-- Frontend/                  # React application
|   |-- public/
|   |-- src/
|   |   |-- assets/
|   |   |-- components/
|   |   |   |-- common/
|   |   |   |-- layout/
|   |   |-- hooks/
|   |   |-- pages/
|   |   |   |-- Dashboard/
|   |   |   |-- Foreigners/
|   |   |   |-- QueryLogs/
|   |   |   |-- Residency/
|   |   |   |-- Restrictions/
|   |   |   |-- SystemUsers/
|   |   |   |-- TravelDocuments/
|   |   |   |-- TravelRecords/
|   |   |   |-- VisasPermits/
|   |   |-- services/
|   |   |-- utils/
|   |   |-- App.jsx
|   |   |-- App.css
|   |   |-- index.css
|   |   |-- main.jsx
|   |-- package.json
|   |-- package-lock.json
|   |-- vite.config.js
|
|-- Backend/                   # Express API
|   |-- src/
|   |   |-- config/
|   |   |-- controllers/
|   |   |-- middleware/
|   |   |-- routes/
|   |   |-- services/
|   |   |-- utils/
|   |-- package.json
|   |-- package-lock.json
|
|-- database/                  # Database development
|   |-- schema/
|   |-- migrations/
|   |-- seeds/
|   |-- queries/
|
|-- docs/
|   |-- diagrams/
|   |-- screenshots/
|   |-- technical/
|
|-- tests/
|   |-- unit/
|   |-- integration/
|   |-- e2e/
|
|-- .gitignore
|-- README.md
|-- README-SETUP.md
```

## Application Modules

1. Dashboard
2. Foreign Nationals Management
3. Travel Documents
4. Travel Records
5. Visas and Permits
6. Restrictions
7. Residency
8. System Users
9. SQL Query Logs

## Team Responsibilities

- Web Application Development: Frontend and Backend
- Database Development: Database Design and SQL Implementation
- Documentation and Testing: Collaborative Development

## Development Environment

The project provides a portable Windows development environment setup.

Refer to [README-SETUP.md](README-SETUP.md) for portable development tools, installation, configuration, and dependency restoration instructions.

The portable development tools package is maintained separately from the Git repository.

## Project Status

The project is currently under development as part of the CME3401 Database Management Systems term project.