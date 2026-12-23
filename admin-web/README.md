# Admin Website – External Dashboard

Static site deployed to GitHub Pages by `.github/workflows/pages.yml`:

- `/` landing page with links to the web app, admin dashboard and Android APK
- `/admin/` **admin dashboard** (Supabase JS + Chart.js), connected to the same Supabase database as the mobile app
  - Overview: KPIs, waste-spike alerts (FR 3), waste trend, rescued food & CO₂ avoided, waste by branch / category / root cause (FR 7)
  - Organizations & branches, charity verification, user role & status management, donations & delivery tracking, AI model results
- `/app/` Flutter web build of the mobile app

Only accounts with the `admin` role can open the dashboard (checked in the page and enforced by Row Level Security).
