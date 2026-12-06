# Point of Sale & Business Manager

A business management and point-of-sale application designed to help small and independent businesses manage their daily operations.

## 🚀 Live Demo

[Open Point of Sale](https://point-of-sale-1-tghr.onrender.com)

## ✨ Features

- **Dashboard:** View important business performance figures.
- **Cyber Services:** Manage services and record customer transactions.
- **Sales Management:** Record product sales and track sales activity.
- **Repair Management:** Manage repair jobs and monitor their progress.
- **Inventory Management:** Keep track of business products and stock.
- **Expense Management:** Record and monitor business expenses.
- **Reports:** Review business performance and financial activity.

## 🛠️ Technology Stack

- **Frontend:** Flutter
- **Backend:** Node.js, Express.js
- **Database:** MongoDB
- **Deployment:** Render

## 🎯 Project Goal

The goal of this project is to provide small business owners with a practical digital tool for managing sales, services, inventory, expenses, repairs, and business performance in one place.

## Platform administration

The administrator portal is available at `/taura` and uses the separately protected `/api/admin/` API. To create the initial platform administrator, configure `MONGODB_URI` and `ADMIN_JWT_SECRET` in `backend/.env`, then run:

```powershell
cd backend
npm run admin:create
npm run dev
```

The creation command prompts for the administrator credentials; no default password is used. Keep `ADMIN_JWT_SECRET` server-side and use a strong randomly generated value. For local Flutter web development, point the app to the backend with `--dart-define=API_BASE_URL=http://localhost:3000/api`.

For the Render-hosted Flutter static site, add **Rewrite** rules in the Render Dashboard from `/taura` and `/taura/*` to `/index.html`. These let Flutter handle direct loads of the client-side admin route instead of Render returning a 404.

## 👨‍💻 Developer

**Taura Anderson**

[GitHub Profile](https://github.com/Taura56)

---

*Built to solve real-world business management challenges through technology.*
