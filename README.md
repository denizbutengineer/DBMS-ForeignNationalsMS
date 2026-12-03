
DBMS-ForeignNationalsMS/
│
├── client/                         # FRONTEND
│   │
│   ├── public/
│   │   └── assets/
│   │
│   ├── src/
│   │   ├── assets/
│   │   │
│   │   ├── components/
│   │   │   ├── layout/
│   │   │   │   ├── Sidebar.jsx
│   │   │   │   ├── Topbar.jsx
│   │   │   │   └── AppLayout.jsx
│   │   │   │
│   │   │   └── common/
│   │   │       ├── DataTable.jsx
│   │   │       ├── Modal.jsx
│   │   │       ├── SearchBar.jsx
│   │   │       └── StatusBadge.jsx
│   │   │
│   │   ├── pages/
│   │   │   ├── Dashboard.jsx
│   │   │   ├── Foreigners.jsx
│   │   │   ├── TravelDocuments.jsx
│   │   │   ├── TravelRecords.jsx
│   │   │   ├── VisasAndPermits.jsx
│   │   │   ├── Restrictions.jsx
│   │   │   ├── Residency.jsx
│   │   │   ├── SystemUsers.jsx
│   │   │   └── QueryLogs.jsx
│   │   │
│   │   ├── services/
│   │   │   └── api.js
│   │   │
│   │   ├── App.jsx
│   │   ├── App.css
│   │   ├── index.css
│   │   └── main.jsx
│   │
│   ├── index.html
│   ├── vite.config.js
│   ├── package.json
│   └── package-lock.json
│
├── server/                         # BACKEND
│   │
│   ├── config/
│   │   └── database.js
│   │
│   ├── routes/
│   │   ├── foreignerRoutes.js
│   │   ├── travelDocumentRoutes.js
│   │   ├── travelRecordRoutes.js
│   │   ├── permitRoutes.js
│   │   ├── restrictionRoutes.js
│   │   ├── residencyRoutes.js
│   │   ├── userRoutes.js
│   │   └── queryLogRoutes.js
│   │
│   ├── controllers/
│   ├── services/
│   ├── repositories/
│   ├── middleware/
│   ├── utils/
│   │   └── queryLogger.js
│   │
│   └── index.js
│
├── database/                       # DATABASE
│   ├── schema.sql
│   ├── seed.sql
│   ├── triggers.sql
│   ├── views.sql
│   ├── procedures.sql
│   └── migrations/
│
├── docs/                           # DOCUMENTATION
│   ├── er-diagram/
│   ├── relational-schema/
│   ├── architecture/
│   └── web-application/
│       └── screenshots/
│
├── tests/
│   ├── api/
│   └── database/
│
├── .env.example
├── .gitignore
├── package.json
├── package-lock.json
└── README.md
