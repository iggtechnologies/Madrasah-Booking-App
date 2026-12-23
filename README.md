# Madrasah Hamidiyah Meeting Room Booking App

Flutter mobile application (Android & iOS) and Node.js + PostgreSQL (pgAdmin-compatible) backend, faithfully reproducing the Madrasah Hamidiyah Meeting Room Booking web app.

## Features
- **Schedule:** 7-day week selector (clicking any unblocked day shows its timetable grid & interactive second-floor plan; blocked days display the block reason), status color legend (`Free`, `Awaiting admin`, `Awaiting department head`, `Booked`, `Reserved by admin`, `Blocked`), time-slot × room grid, and interactive second-floor plan.
- **Booking & Approvals:** Transactional clash checks, room capacity & department restriction enforcement, two-stage approval (`Admin` → `Department head`, or `Admin` for both when a department has no head), required rejection notes, and booking cancellation.
- **My Requests & Approvals:** Dedicated tabs with live pending approval count badge and 4-step approval timeline modal.
- **Admin:** Manage rooms (name, capacity, department restriction, hide/show, remove), time slots, blocked days (one date or weekly recurring), departments, access list (manual + CSV import/template, reset sign-in), and weekly/monthly schedule CSV import & bookings CSV export.
- **Auth:** Per-user `scrypt` password authentication with first-login password setup for invited 8-digit ITS members.

## Running the Backend (`backend/`)
1. `cd backend && npm install`
2. *(Optional for pgAdmin / PostgreSQL)* Create a database in pgAdmin, run `backend/db/schema.sql`, and set `DATABASE_URL` in `backend/.env` (see `backend/.env.example`). If `DATABASE_URL` is omitted, the server uses a local persistent database in `backend/data/db.json`.
3. `npm start` (runs on `http://0.0.0.0:4000`)
4. Default seeded Admin ITS: `12345678` (on first login, leave password blank or enter your new password to set it up).

## Running the Flutter App (`mobile/`)
1. `cd mobile && flutter pub get`
2. `flutter run` (Android emulator uses `http://10.0.2.2:4000` by default; physical devices can set the server IP under **Server settings** on the sign-in screen).
