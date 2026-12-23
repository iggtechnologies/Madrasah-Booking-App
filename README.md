<<<<<<< HEAD
# Madrasah Hamidiyah Meeting Room Booking App

A full-stack **Flutter** mobile application (Android & iOS) and **Node.js + Express + PostgreSQL** backend for managing meeting room bookings at **Madrasah Hamidiyah**, designed in the Madrasah's mahogany-and-gold theme.

---

## Features

### Schedule & Floor Plan
- **7-Day Week Strip & Date Navigation:** Browse by day or week (`< Week`, `<`, date picker, `>`, `Week >`, `Today`). Selecting any unblocked day displays its schedule grid and floor plan; whole-day blocked dates display the block reason.
- **Time-Slot × Room Timetable:** Sticky time column with color-coded status cells (`Free`, `Awaiting admin`, `Awaiting dept head`, `Booked`, `Reserved`, `Blocked`, `Past`).
- **Interactive Second-Floor Plan:** Tap marked rooms (`Saulat Room`, `Maskan Zuyuf`, `Library`, `Hadeeqat Room 1`, `Hadeeqat Room 2`) directly on the floor plan to book. **Saulat Room** displays its 11-seat (`1`–`11`) circle-in-square seating layout.

### Booking & Two-Factor Approval Workflow
- **Clash, Capacity & Department Enforcement:** Transactional server-side checks prevent double-bookings, enforce room seating limits, and respect department-only room restrictions.
- **Admin Auto-Approval:** Bookings created by an **Admin** are approved immediately with no further approval required.
- **Two-Stage Approval (Non-Admin Bookings):**
  1. **Stage 1:** Reviewed by an **Admin** (`pending_admin` → `pending_head`).
  2. **Stage 2:** Routed to **Moiz Ghadiali** (or the department head when configured) (`pending_head` → `approved`).
- **Rejection Notes & Cancellations:** Rejecting a request requires a reason note; requesters and admins can cancel active bookings.

### My Requests, Approvals & Admin Panel
- **My Requests:** Track all submitted bookings and view the 4-step approval timeline.
- **Approvals:** Live pending-count badge and one-tap approve or detailed review.
- **Admin Panel:**
  - Manage rooms (rename, capacity, department restriction, hide/show, remove, add).
  - Configure time slots (add/remove with overlap validation).
  - Manage blocked days (one-time date or weekly recurring weekday, specific room or all rooms, **optional start & end time range** or all-day block).
  - Manage departments and the **Access List** (8-digit ITS numbers, roles: `coordinator`, `head`, `admin`, CSV bulk upload/template, reset sign-in).
  - Bulk load weekly/monthly schedules via CSV (with clash detection preview) and export all bookings to CSV.

### Authentication
- Per-user `scrypt` password hashing (no hardcoded passwords).
- First-login password setup flow for invited 8-digit ITS members on the access list.

---

## Project Structure

```
BookingAppSaifee/
├── backend/
│   ├── db/
│   │   ├── index.js        # PostgreSQL (Supabase/pgAdmin) + local JSON fallback
│   │   ├── schema.sql      # PostgreSQL schema
│   │   └── seed.js         # Initial rooms, slots, departments, and default admin
│   ├── routes/
│   │   ├── auth.js         # ITS check, first-login setup, login, logout, /me
│   │   └── api.js          # State, transactional bookings, approvals, admin & CSV
│   ├── server.js           # Express app entry point
│   ├── test_api.js         # Backend E2E test suite
│   └── test_postgres.js    # PostgreSQL integration tests
├── mobile/
│   ├── assets/             # floor-plan.jpg & logo.svg
│   ├── lib/
│   │   ├── models/         # Data models (RoomModel, BookingEntry, DayBlock, etc.)
│   │   ├── screens/        # Gate, Schedule, Requests, Approvals, Admin
│   │   ├── services/       # ApiService & AppState
│   │   ├── theme/          # Mahogany & gold AppTheme
│   │   ├── utils/          # Date/time & CSV utilities
│   │   └── widgets/        # HeaderBanner, FloorPlanView, BookingDialog, DetailDialog
│   └── test/               # 22 unit & widget tests
└── .github/workflows/      # Keep-alive workflows for Render & Supabase
```

---

## Getting Started

### 1. Backend (`backend/`)
1. Install dependencies:
   ```bash
   cd backend
   npm install
   ```
2. Configure `backend/.env` (see [`.env.example`](backend/.env.example)):
   ```env
   DATABASE_URL=postgresql://user:password@host:5432/database
   PORT=4000
   ```
   - Works with **Supabase** (SSL auto-enabled), **Render PostgreSQL**, or local **pgAdmin / PostgreSQL**.
   - If `DATABASE_URL` is omitted, it falls back to a local persistent store at `backend/data/db.json`.
   - All 7 tables (`rooms`, `app_config`, `roster`, `sessions`, `entries`, `blocks`, `schedules`) and initial seed data are created automatically on startup.
3. Start the server:
   ```bash
   npm start
   ```
   Default seeded Admin ITS: `12345678` (set your personal password on first sign-in).

### 2. Mobile App (`mobile/`)
1. Install Flutter packages:
   ```bash
   cd mobile
   flutter pub get
   ```
2. Run on an emulator/device or build a release APK:
   ```bash
   flutter run
   # or
   flutter build apk --release
   ```
   *(The app defaults to the deployed Render backend URL, and can be switched anytime under **Server settings** on the sign-in screen.)*

---

## Testing
- **Flutter unit & widget tests (22 tests):**
  ```bash
  cd mobile
  flutter test
  ```
- **Backend E2E tests:**
  ```bash
  node backend/test_api.js
  ```

---

## Future Scope
- Push notifications
- Interactive seat selection
- Recurring room bookings
- Calendar sync (ICS/Google)
- Usage analytics dashboard
- QR check-in
- Offline mode caching
- Multi-floor support
=======
# madrasah_room_booking

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
"# Madrasah-Booking-App" 
>>>>>>> 4959ef84a60198d56cc21d8a2a77d652059e335e
