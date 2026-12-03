#foreign-nationals-system/
#│
#├── client/                         # Frontend
│   ├── public/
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
│   │   └── main.jsx
│   │
│   ├── index.html
│   └── package.json
│
├── server/                         # Backend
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
│   │
│   ├── services/
│   │
│   ├── repositories/
│   │
│   ├── middleware/
│   │
│   ├── utils/
│   │   └── queryLogger.js
│   │
│   └── index.js
│
├── database/                       # Database
│   ├── schema.sql
│   ├── seed.sql
│   ├── triggers.sql
│   ├── views.sql
│   ├── procedures.sql
│   └── migrations/
│
├── docs/                           # Documentation
│   ├── er-diagram/
│   ├── relational-schema/
│   ├── web-application/
│   │   └── screenshots/
│   └── architecture/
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
