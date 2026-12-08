# Kay-Anlog Connect — Barangay Information & Resident Services System

**Kay-Anlog Connect** is a full-stack **Laravel 13** web application and REST API built for **Barangay Kay-Anlog, Calamba City, Laguna** (with a companion Flutter Android application in `kaconnect/`). It digitalizes barangay resident registry management, household records, demographic sector tagging (Senior Citizen, PWD, Solo Parent, 4Ps, Youth/SK, Indigent), online certificate requests with QR pickup passes, digital/cash payment settlement, blotter mediation tracking, confidential **Online Sumbong** incident reporting with bilingual auto-categorization, and real-time **Civic Safety & Advisories** monitoring (weather heat index, Taal volcanic smog/eruption detection, USGS seismic monitoring, and `#WalangPasok` class-suspension alerts).

**Live Production Deployment:** <https://ka-connect.onrender.com>  
**Course:** WEBDEV3 – Web Framework (Laravel) Development, Trimex Colleges – Biñan, Laguna  
**Section / Schedule:** BSIT WITMWD5M1 / Saturday 8:00 PM – 10:00 PM  
**Instructor:** Alfred Paldez  
**Group Members:**
- Dixon, Kiervin P.
- Ilaida, Jannyca D.
- Baral, Radina

---

## Technology Stack

| Layer | Technology |
| --- | --- |
| Backend Framework | Laravel 13.31 (PHP 8.3+ / 8.5 local, PHP 8.4 production container) |
| Frontend & Assets | Blade Templates & Components, Vite 8, CSS, Lucide Icons |
| Database | PostgreSQL 17 (Supabase production with Row-Level Security) / SQLite or MariaDB (local dev) |
| Mobile Companion | Flutter 3.x / Dart (`kaconnect/`) consuming `/api/v1/*` with Bearer token auth |
| Third-Party APIs | Open-Meteo (Weather, Heat Index, Air Quality/SO₂), USGS Earthquake Feed, Google News / PHIVOLCS RSS, Brevo Email API, PhilSMS, PayPal & Maya Checkout, Firebase Cloud Messaging (HTTP v1) |
| Automated Testing | PHPUnit (`php artisan test`), Laravel Pint code style |

---

## Core Features

1. **Public Barangay Portal & Live Civic Safety Monitor (`/`)**
   - Real-time local heat index, rain/storm status, Taal Vog air-quality index (`SO₂` & `PM2.5`), USGS Calamba-radius seismic feed, and automatically published `#WalangPasok` / emergency advisories.
   - Public service directory, fee schedule, office hours, interactive chatbot helper, and direct Android APK download (`/download/android`).
2. **Barangay Staff Workspace (`/dashboard`, `/residents`, `/households`, `/officials`, `/service-requests`, `/certificates`, `/incident-reports`, `/blotters`)**
   - Full CRUD management of Residents (with many-to-many **Barangay Sectors** tagging and filtering), Households, Barangay Officials, Certificates (printable + QR verification + release logging), and Blotter Mediation Cases.
   - Verification queue for resident document/blotter requests with automatic eligibility checks, cash receipt confirmation, and QR pickup pass scanner.
   - Incident report triage (`Online Sumbong`) with confidential identity shielding and live status updates.
3. **Verified Resident Portal (`/account/*`) & REST API (`/api/v1/*`)**
   - Self-registration verified via single-use, 24-hour SMS registration codes issued by barangay staff.
   - Request Barangay Clearance, Certificate of Residency, Indigency, Good Moral, or Blotter mediation online, pay via PayPal/Maya or Cash-at-Hall, and present a QR pickup pass.
   - Submit **Online Sumbong** reports with photo/PDF evidence and bilingual automatic incident categorization.

---

## Local Installation & Setup

### Prerequisites
- PHP **8.3+** (with `pdo_sqlite` or `pdo_pgsql` / `pdo_mysql`, `mbstring`, `openssl`, `curl`, `fileinfo`)
- Composer **2.x**
- Node.js **20+** and npm
- Git

### Step-by-Step Setup

```bash
# 1. Clone the repository
git clone https://github.com/khier12/BarangayInformationSystem.git
cd BarangayInformationSystem

# 2. Install PHP and JavaScript dependencies
composer install
npm install

# 3. Create your local environment file and generate an application key
cp .env.example .env
php artisan key:generate

# 4. Create the local SQLite database file (or configure MySQL/PostgreSQL in .env)
touch database/database.sqlite

# 5. Run database migrations and load realistic barangay seed data
php artisan migrate --seed

# 6. Link public storage for official photos and evidence attachments
php artisan storage:link

# 7. Compile frontend assets
npm run build

# 8. Start the local Laravel development server
php artisan serve
```

Visit <http://localhost:8000> in your browser.

---

## Environment Configuration (`.env`)

All third-party credentials are read from `.env` through `config/services.php`, `config/payments.php`, and `config/civic_safety.php` — never hardcoded in source files. See [`.env.example`](.env.example) for the full list of sanitized variables:

- `APP_NAME`, `APP_ENV`, `APP_KEY`, `APP_URL`
- `DB_CONNECTION`, `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`
- `BREVO_API_KEY`, `MAIL_MAILER`, `MAIL_FROM_ADDRESS`
- `PHILSMS_API_URL`, `PHILSMS_API_TOKEN`, `PHILSMS_SENDER_ID`
- `PAYPAL_MODE`, `PAYPAL_CLIENT_ID`, `PAYPAL_CLIENT_SECRET`, `PAYPAL_WEBHOOK_ID`
- `MAYA_MODE`, `MAYA_PUBLIC_KEY`, `MAYA_SECRET_KEY`
- `FIREBASE_PROJECT_ID`, `FIREBASE_CREDENTIALS_JSON`
- `CIVIC_SAFETY_AUTO_PUBLISH`, `CIVIC_SAFETY_AUTO_EMAIL`

---

## Custom Artisan Commands

| Command | Description |
| --- | --- |
| `php artisan barangay:daily-summary {--date=}` | Prints a daily operational summary table (residents, households, service requests, certificates, collections, incidents, blotters, active advisories, and RBIM sector counts). |
| `php artisan civic-safety:sync` | Fetches live Open-Meteo weather/air-quality, USGS seismic, PHIVOLCS, and news feeds and auto-publishes critical advisories. |
| `php artisan civic-safety:simulate {scenario}` | Simulates a `#WalangPasok`, heat danger, Taal Vog, eruption, or earthquake advisory for testing. |
| `php artisan payments:sync {--limit=20}` | Synchronizes pending PayPal checkouts and expires abandoned payment sessions. |
| `php artisan push:test {email} {--urgent}` | Sends a test Firebase Cloud Messaging push notification to a registered resident's Android device. |

---

## Running Automated Tests & Code Style Checks

```bash
# Run the full PHPUnit feature and unit test suite
php artisan test

# Check PSR-12 / Laravel Pint formatting
php vendor/bin/pint --test
```

---

## License

Developed as an academic final project for **WEBDEV3 – Web Framework (Laravel) Development** at Trimex Colleges – Biñan, Laguna.
