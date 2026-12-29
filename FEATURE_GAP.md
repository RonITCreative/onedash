# Feature Gap Audit: `onedash` vs `mdashreact`

**Audit Date:** 2026-12-29  
**Scope:** Full read-only comparison of routes, pages, components, forms, state, API calls, auth/permissions, environment/config, static assets, database schemas, and Composer/npm dependencies across `mdashreact/` (reference testing site) and `onedash/` (target main site).

---

## Executive Summary

Unexpectedly, `onedash/` is **already at near-complete code parity** with the active testing site in `mdashreact/public_html/` (and is slightly ahead on ERP invoice pagination and schema/security hardening from recent commits `fae781c`, `abb1917`, `a6aba6f`, and `5b1948f`):

- **Frontend SPA (`frontend/src/` vs active `mdashreact/public_html/assets/`):** All 176 asset files in `mdashreact/public_html/assets/` are byte-for-byte identical to `onedash` commits `abb1917` (89 files) and `a6aba6f` (87 files). All 17 active routes, pages, modals, and API service modules in `mdashreact`'s active build already exist in `onedash/frontend/src/`, and `onedash` (`5b1948f`) additionally includes ERP Invoice pagination (`page`, `limit` up to 500, `locate_id`, `locate_code`). `npx tsc --noEmit` passes with 0 errors.
- **Backend PHP (`backend/` vs `mdashreact/public_html/backend/`):** All PHP controllers, services, access guards, and role modules match, with `onedash` ahead on `ErpController.php`, `ErpInvoiceService.php`, `ErpService.php`, `01_schema_all_tables.sql`, and migrations `002_aging_audit_fixes.sql`, `016_ux_improvements.sql`, `017_normalize_paid_in_one_up.sql`, and `018_prelaunch_audit_fixes.sql`. All PHP files pass `php -l`.
- **Actual Gaps / Broken / Ambiguous Items Found:**
  1. **Missing PHP Composer dependencies (`backend/vendor/`)** — breaks PDF generation (`FPDF`), PDF parsing (`Smalot\PdfParser`), and SMTP email delivery (`PHPMailer`) across auth OTP, payments, ERP, aging, credit memos, and product imports.
  2. **Broken/Missing Brand Images under `/pics/*` (`public/pics/` & `public/index.php`)** — `LoginPage.tsx` requests `/pics/mgp-clearbg1.png` (and `Acc-clear1.png` exists in `frontend/public/pics/` and `mdashreact/public_html/pics/`), which 404s when served from `onedash/public/`.
  3. **Ambiguous Retired Feature — Internal Team Chat (`/chat`)** — Removed from `mdashreact`'s active frontend (`public_html/assets/index-ivUxcEO9.js`) and active backend (`public_html/backend/`), moved into `mdashreact/.trash/`, yet 8 chat endpoint files remain in `mdashreact/public_html/table_settings/` and the `chat` table remains in both DB schemas. **Requires user decision.**
  4. **Missing Runtime Branding Upload (`backend/storage/branding/`)** — Custom uploaded logo is absent in `onedash` (runtime user upload, gitignored).
  5. **Security Hygiene in `config.ini.example`** — Inherited sample credentials/encryption key in `onedash/config.ini.example` should be replaced with empty/placeholder values.
  6. **Missing `lint` / `test` scripts & `public/` SPA deployment check** — `frontend/package.json` lacks `lint`/`test` scripts (same as `mdashreact`), and `public/index.php` relies on `frontend/dist/` rather than copied `public/assets/`.

---

## 1. Missing, Incomplete, or Broken Items in `onedash`

### Gap 1: PHP Composer `vendor/` Dependencies Missing (`PHPMailer`, `FPDF`, `Smalot\PdfParser`)
- **Status:** **Done** (`composer install` completed in `backend/`; verified `PHPMailer`, `FPDF`, and `Smalot\PdfParser\Parser` autoload via `backend/bootstrap/app.php`)
- **Description:** `onedash/backend/composer.json` and `onedash/backend/composer.lock` declare `phpmailer/phpmailer` (`^7.0`), `setasign/fpdf` (`^1.8`), and `smalot/pdfparser` (`^2.12`), but `onedash/backend/vendor/` is not installed. `backend/bootstrap/app.php` checks for `backend/vendor/autoload.php` and skips loading when missing, causing runtime failures in:
  - OTP login emails & Admin OTP vault resets (`AuthService.php`, `AdminOpsService.php`)
  - Charge receipt emails & card notifications (`PaymentChargeService.php`, `PaymentMethodMutationService.php`, `TrackerMutationService.php`)
  - ERP document emails (`ErpDocumentService.php`, `ErpInvoiceService.php`)
  - Branded FPDF generation for SO, PO, Quotes, Invoices, Credit Memos, Statements, Receipts, CC/ACH Auth Forms, and Aging Summary PDFs (`PdfGeneratorService.php`, `AgingPdfService.php`)
  - PDF parsing for CC/ACH bulk imports, Product catalog PDF imports, and Credit Memo PDF parsing (`PaymentImportExportService.php`, `ProductImportService.php`, `CreditMemoPdfMutationService.php`)
- **Source Files (reference):** `mdashreact/public_html/backend/vendor/` (installed via Composer)
- **Target Files:** `onedash/backend/vendor/` (generated via `composer install` inside `onedash/backend/`)
- **Backend / Database Needs:** Run `composer install` (PHP 8.2+ with `mbstring`, `zip`, `gd` extensions as needed). No DB changes.
- **Priority:** **P0 — Critical**
- **Estimated Effort:** 15 minutes (install + verify autoloader & class availability)

---

### Gap 2: Missing Brand Logo Static Assets in Web Root (`public/pics/` & `public/index.php` Routing)
- **Status:** **Done** (Copied `mgp-clearbg1.png` and `Acc-clear1.png` into `public/pics/` from `frontend/public/pics/`; added `/pics/*` fallback handling in `public/index.php` and `public/.htaccess`)
- **Description:** `LoginPage.tsx` (line 134) renders `<img src={hasCustomLogo ? customLogoSrc : '/pics/mgp-clearbg1.png'} ... />`. In `mdashreact/public_html/pics/`, both `mgp-clearbg1.png` (39,160 B) and `Acc-clear1.png` (42,948 B) exist directly under web root. In `onedash`, those two files exist in `frontend/public/pics/` (which Vite copies into `frontend/dist/pics/`), **not** in `onedash/public/pics/` (which only contains `mgp-clear.png`). Furthermore, `public/.htaccess` (line 62) excludes `/pics` from rewriting to `index.php`, and `public/index.php` only serves `/assets/*` (not `/pics/*`). As a result, when served from `onedash/public/`, `/pics/mgp-clearbg1.png` fails with 404 and falls back to the tiny 1,083 B favicon `/pics/mgp-clear.png`.
- **Source Files (reference):** `mdashreact/public_html/pics/mgp-clearbg1.png`, `mdashreact/public_html/pics/Acc-clear1.png` (already present in `onedash/frontend/public/pics/`)
- **Target Files:**
  - `onedash/public/pics/mgp-clearbg1.png` and `onedash/public/pics/Acc-clear1.png` (copy from `onedash/frontend/public/pics/`)
  - Optional hardening in `onedash/public/index.php` to also fall back to `frontend/dist/pics/` if `public/pics/` is missing a built image
- **Backend / Database Needs:** None.
- **Priority:** **P1 — High**
- **Estimated Effort:** 15 minutes

---

### Gap 3: Internal Team Chat (`/chat`) — Ambiguous / Retired vs Partially Present in `mdashreact`
- **Status:** **Skipped (Parity with Active `mdashreact` Build; Pending Explicit Request to Restore)** — Team Chat is absent from `mdashreact`'s active `public_html/assets/` bundle and `public_html/backend/` (`ChatController`/`ChatService` exist only in `mdashreact/.trash/`). Kept excluded in `onedash` to match active testing-site behavior; can be restored later if desired.
- **Description:**
  - **In `mdashreact/.trash/`:** Contains a complete Internal Team Chat module:
    - Frontend: `.trash/frontend/src/features/chat/ChatPage.tsx`, `.trash/frontend/src/services/chatService.ts`, nav item & badge in `.trash/frontend/src/components/AppShell.tsx`
    - Backend: `.trash/backend/controllers/ChatController.php`, `.trash/backend/services/ChatService.php`, `.trash/api/chat.php`, `.trash/access/{admin,receivable}/{fetch_messages,send_message}.php`
  - **In `mdashreact/public_html/` (active testing site):**
    - `public_html/index.html` -> `public_html/assets/index-ivUxcEO9.js` has **NO** `/chat` route, **NO** `ChatPage`, and **NO** `Team Chat` menu item.
    - `public_html/backend/` has **NO** `ChatController.php` or `ChatService.php`.
    - However, `public_html/table_settings/` still contains 8 chat files (`fetch_convo.php`, `send_message.php`, `get_unread_count.php`, `get_users_unread_chat.php`, `mark_as_read.php`, `fetch_typing_status.php`, `update_typing_status.php`, `download_file.php`), 5 of which call non-existent `\Mdash\Controllers\ChatController`.
  - **In `onedash/`:** No `/chat` UI, controller, service, or `table_settings/` chat endpoints exist, though the `chat` table exists in `u416162286_onedash.sql` and `01_schema_all_tables.sql`.
- **Source Files (reference, if restoration is desired):**
  - `mdashreact/.trash/frontend/src/features/chat/ChatPage.tsx`
  - `mdashreact/.trash/frontend/src/services/chatService.ts`
  - `mdashreact/.trash/backend/controllers/ChatController.php`
  - `mdashreact/.trash/backend/services/ChatService.php`
  - `mdashreact/.trash/api/chat.php`
  - `mdashreact/public_html/table_settings/{fetch_convo,send_message,get_unread_count,get_users_unread_chat,mark_as_read,fetch_typing_status,update_typing_status,download_file}.php`
- **Target Files (if restoration is requested):**
  - `onedash/frontend/src/features/chat/ChatPage.tsx`
  - `onedash/frontend/src/services/chatService.ts`
  - `onedash/frontend/src/config/endpoints.ts`, `App.tsx`, `components/AppShell.tsx`, `features/index.ts`, `services/index.ts`
  - `onedash/backend/controllers/ChatController.php`, `onedash/backend/services/ChatService.php`
  - `onedash/public/api/index.php` (`/api/chat` route) and `onedash/backend/storage/chat_attachments/` (with `FileStreamController` or safe attachment streaming)
- **Backend / Database Needs:** `chat` table already exists in `01_schema_all_tables.sql` and `u416162286_onedash.sql`; needs `ChatController` updated to current `RoleGuard::ALL_ROLES` (including `ADMIN_SALES` if applicable) and `FileStreamController` download endpoint instead of raw SQL in `table_settings/download_file.php`.
- **Priority:** **TBD (P2 if requested; Skip if intentionally retired)**
- **Estimated Effort (if requested):** 3–4 hours (adapt to current `endpoints.ts`, `/api/chat`, `RoleGuard`, dark mode, and secure file streaming)

---

### Gap 4: Custom Company Branding Logo Upload Missing (`backend/storage/branding/`)
- **Status:** **Manual Setup Required** (Runtime uploaded logo under gitignored `backend/storage/branding/`; verified `CompanySettingsService::getSettings()` safely falls back to `/pics/mgp-clear.png` when missing on disk until re-uploaded via `/company-settings`)
- **Description:** `mdashreact/public_html/backend/storage/branding/` contains `company_logo_f48ebb680144a6f8.png` (266,744 B), whereas `onedash/backend/storage/` is empty except `.htaccess` (since `backend/storage/*` is in `.gitignore`). Additionally, `onedash/u416162286_onedash.sql` `system_settings.company_settings` references `company_logo_5d921bbace9dd3cb.png`. When a `logo_filename` in the DB is missing on disk, `CompanySettingsService` / `FileStreamController` will not find the custom logo until re-uploaded via **Company Settings** (`/company-settings`).
- **Source Files (reference):** `mdashreact/public_html/backend/storage/branding/company_logo_f48ebb680144a6f8.png`
- **Target Files:** `onedash/backend/storage/branding/<uploaded_logo>.png` (runtime storage; should be uploaded via `/company-settings` after setup)
- **Backend / Database Needs:** None (handled by `CompanySettingsController` & `system_settings` table).
- **Priority:** **P2 — Medium (Manual setup / deployment item)**
- **Estimated Effort:** 5 minutes (re-upload custom company logo in `/company-settings` UI)

---

### Gap 5: Non-Placeholder Sample Credentials in `onedash/config.ini.example`
- **Status:** **Done** (Sanitized `config.ini.example` to safe placeholders matching `config.php.example`)
- **Description:** While `onedash/config.php.example` uses clean placeholders (`getenv(...)`), `onedash/config.ini.example` (inherited from `mdashreact/config.ini.example`) contains literal SMTP password, DB password, and `encryption_key` values. Template `.example` files should never ship real or test credentials.
- **Source Files (reference):** `onedash/config.ini.example`, `onedash/config.php.example`
- **Target Files:** `onedash/config.ini.example`
- **Backend / Database Needs:** None.
- **Priority:** **P1 — High (Security hygiene)**
- **Estimated Effort:** 5 minutes

---

### Gap 6: Frontend Build / SPA Hosting Alignment & Lint/Test Tooling
- **Status:** **Done (Build & Asset Routing Verified; No Repo Lint/Test Suite)** — Verified `tsc -b && vite build` outputs cleanly to `frontend/dist/`, `public/index.php` resolves `/`, `/assets/*`, and `/pics/*`, and all backend PHP files pass `php -l`. Note that `frontend/package.json` does not define `lint` or `test` scripts and `backend/composer.json` has no test suite.
- **Description:**
  - `mdashreact/public_html/` deploys built Vite files directly in web root (`index.html`, `assets/*`). In `onedash`, Vite builds into `frontend/dist/`, `public/app/` and `public/assets/` are `.gitignore`d, and `public/index.php` + `public/.htaccess` serve `frontend/dist/index.html` and `frontend/dist/assets/*` dynamically. That design works on PHP servers, **except** `/pics/*` (see Gap 2) and requires ensuring `npm run build` is run so `frontend/dist/` is always synced with `frontend/src/` (`5b1948f` built `index-Dm1cBvNE.js`).
  - `onedash/frontend/package.json` defines `dev`, `build`, `preview`, with **no `lint` or `test` scripts**, and `backend/composer.json` has no automated test suite.
- **Source Files (reference):** `mdashreact/public_html/index.html`, `mdashreact/public_html/assets/*`
- **Target Files:** `onedash/frontend/package.json`, `onedash/public/index.php`, `onedash/public/.htaccess`
- **Backend / Database Needs:** None.
- **Priority:** **P2 — Medium**
- **Estimated Effort:** 30–60 minutes (verify `vite build` output & `public/index.php` asset resolution; optionally add `typecheck`/`lint` script if desired)

---

### Gap 7: Legacy / Older Artifacts in `mdashreact` Reviewed & Intentionally Excluded (Confirm No Need)
- **50 Legacy `public/table_settings/*.php` scripts:** Archived cleanly in `onedash/backend/legacy_archive/table_settings/` (`backend/legacy_archive/README.md`). Zero references exist in `onedash/frontend/src/`, `onedash/backend/`, `onedash/public/access/`, or `onedash/public/api/`.
- **Legacy `public/table_settings/import_ach_cc_pdf.php` & `import_payment_pdf.php` (only in `mdashreact/public_html/public/table_settings/`):** Superseded by `/api/payments?action=import_parse` (`PaymentImportExportService.php`).
- **Duplicate `public_html/table_settings/upload_creditmemo.php`:** Superseded by `public/table_settings/upload_credit_memo.php` -> `CreditMemoController::handleUpload()`.
- **Older `mdashreact/public_html/public/dist/` build:** Outdated 13-route bundle missing `/products`, `/company-settings`, `/payments/vault/:payId`, `/payments/customer/:customerId`.
- **Debug/Test Scripts (`public/diag.php`, `table_settings/test_import.php`, `table_settings/test_pdf.php`):** Debug utilities in `mdashreact` — excluded per security rules.
- **Secrets (`mdashreact/config.php`):** Live/test credentials — excluded per security rules.

---

## 2. Features Already Verified at Parity (or Ahead in `onedash`)

| Area | `onedash` Status vs `mdashreact` | Key Files Verified |
|---|---|---|
| **Auth, OTP, CSRF, Session, Role Guards** | 100% parity (code identical; `onedash` adds `018` schema fixes) | `backend/access/*.php`, `backend/controllers/AuthController.php`, `frontend/src/features/auth/LoginPage.tsx`, `frontend/src/context/AuthContext.tsx` |
| **Dashboard KPIs & Goals** | 100% parity (Today/Week/Month/Year/Date presets, Role dashboards) | `backend/controllers/DashboardController.php`, `backend/services/DashboardService.php`, `frontend/src/features/dashboard/DashboardPage.tsx` |
| **Customers & Customer 360** | 100% parity (Search, Stage/Status/Owner/Column filters, `ARCHIVED` + Restore, `Payment Info` & `Payments` tabs, Notes, Contacts, Quotes/SO/Statement shortcuts) | `backend/controllers/CustomerController.php`, `backend/services/CustomerService.php`, `frontend/src/features/customers/CustomersPage.tsx`, `frontend/src/features/erp/ErpModals.tsx` |
| **OneUp ERP (Quotes, SO, Invoices, PO, RN, Vendors, Accounting)** | **Ahead in `onedash`** (`5b1948f` adds invoice pagination up to 500 + `locate_id`/`locate_code`) | `backend/controllers/ErpController.php`, `backend/services/Erp*.php`, `backend/services/AccountingReportsService.php`, `frontend/src/features/erp/*.tsx` |
| **Products Catalog & Import/Export** | 100% parity (Categories, XLSX/XLS/CSV/PDF import & export) | `backend/services/ProductImportService.php`, `backend/services/ProductExportService.php`, `frontend/src/features/products/*.tsx` |
| **Payments Vault, Security Gate & Card Validator** | 100% parity (Personal security code gate, 5-attempt/15-min lockout, Restricted Vault `/payments/vault/:payId`, Customer Payment Page `/payments/customer/:customerId`, PCI CVV removal, 4-step Bulk Vault Password Reset, Manual Auth + Receipt/Invoice email, CC/ACH Import/Export PDF, ABA routing bank lookup, same-as-shipping billing toggle) | `backend/controllers/PaymentController.php`, `backend/services/Payment*.php`, `backend/services/CardValidatorService.php`, `frontend/src/features/payments/**/*.tsx` |
| **Trackers (Main, Open, Processed, Legacy SO, Process, Transactions)** | 100% parity (Scoped CSV/XLSX exports per mode, inline tracking/status edits, invoice sync, Paid email) | `backend/controllers/TrackerController.php`, `backend/services/Tracker*.php`, `backend/services/MainTrackerExportService.php`, `frontend/src/features/trackers/TrackersPage.tsx` |
| **Aging Report & Snapshot Immutability** | 100% parity (+ `002_aging_audit_fixes.sql` migration in `onedash`) | `backend/controllers/AgingController.php`, `backend/services/Aging*.php`, `backend/services/aging/*.php`, `frontend/src/features/aging/**/*.tsx` |
| **Credit Memos (Legacy + ERP Approval & Application)** | 100% parity (+ `016_ux_improvements.sql` in `onedash`; filename `{PHARMACY}_CM_{CODE}.pdf`) | `backend/controllers/CreditMemoController.php`, `backend/services/CreditMemo*.php`, `frontend/src/features/credit-memos/*.tsx` |
| **Company Settings & Branding** | 100% parity (Dynamic website name, logo, addresses, EIN, support/admin emails, SMTP test) | `backend/controllers/CompanySettingsController.php`, `backend/services/CompanySettingsService.php`, `frontend/src/features/settings/CompanySettingsPage.tsx` |
| **System Logs, Training, Users, Junk Files, Notifications** | 100% parity (5 log tabs, OTP vault code reset per user, notification deep-links) | `backend/controllers/{Logs,AdminOps,Notification,RoleAccess,FileStream}Controller.php`, `frontend/src/features/{logs,training,users,junk-files}/*.tsx` |
| **Web Server Security & API Router** | **Ahead in `onedash`** (Security headers + archive block in `.htaccess`; 404 on unknown API route) | `public/.htaccess`, `public/api/index.php` |

---

## 3. Open Questions / Clarifications Needed Before Phase 2

1. **Internal Team Chat (`/chat`):** `mdashreact` has Team Chat removed from its active compiled bundle (`public_html/assets/`) and archived in `.trash/`, while 8 legacy chat scripts remain in `public_html/table_settings/` and the `chat` DB table still exists. Should `onedash` **keep Team Chat excluded** (matching `mdashreact`'s active build) or **restore/rebuild Team Chat** from the archived implementation?
2. **Legacy Customer Form Behavior (`MDashReact_Client_Demo_Notes_12172026.md` item #4):** In **both** `mdashreact` and `onedash`, `ErpCustomerModal` (`frontend/src/features/erp/ErpModals.tsx`) still places **Billing Address** first and keeps **Phone** optional without a **Fax Number** field (marked pending client confirmation in the Dec 17 Demo Notes). Should we keep parity with `mdashreact`'s current live behavior, or implement the Shipping-first + Fax layout as part of this work?
3. **Database Migration State:** `onedash` includes migrations `002_aging_audit_fixes.sql`, `016_ux_improvements.sql`, `017_normalize_paid_in_one_up.sql`, and `018_prelaunch_audit_fixes.sql` (which `u416162286_onedash.sql` shows largely applied except verify `018` foreign keys if running against a fresh DB). Confirm whether we should also keep `public/access/*` legacy shims or leave them untouched.
