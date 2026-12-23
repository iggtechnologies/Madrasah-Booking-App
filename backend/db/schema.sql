-- PostgreSQL schema for Madrasah Hamidiyah Meeting Room Booking App (pgAdmin compatible)

CREATE TABLE IF NOT EXISTS rooms (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  capacity INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  only_dept TEXT NOT NULL DEFAULT '',
  map_json JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS app_config (
  id TEXT PRIMARY KEY DEFAULT 'main',
  slots_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  depts_json JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS roster (
  its CHAR(8) PRIMARY KEY,
  name TEXT NOT NULL,
  dept TEXT NOT NULL DEFAULT '',
  role TEXT NOT NULL DEFAULT 'coordinator' CHECK (role IN ('coordinator', 'head', 'admin')),
  password_hash TEXT,
  last_sign_in_at BIGINT
);

CREATE TABLE IF NOT EXISTS sessions (
  token TEXT PRIMARY KEY,
  its CHAR(8) NOT NULL REFERENCES roster(its) ON DELETE CASCADE,
  created_at BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS entries (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('booking', 'reserved', 'blocked')),
  status TEXT NOT NULL CHECK (status IN ('pending_admin', 'pending_head', 'approved', 'rejected', 'cancelled')),
  room TEXT NOT NULL,
  date CHAR(10) NOT NULL,
  start_time CHAR(5) NOT NULL,
  end_time CHAR(5) NOT NULL,
  by_its CHAR(8) NOT NULL,
  at_ts BIGINT NOT NULL,
  reason TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL DEFAULT '',
  people INTEGER NOT NULL DEFAULT 0,
  dept TEXT NOT NULL DEFAULT '',
  admin_by CHAR(8),
  admin_at BIGINT,
  admin_note TEXT,
  head_by CHAR(8),
  head_at BIGINT,
  head_note TEXT,
  rej_by CHAR(8),
  rej_at BIGINT,
  rej_note TEXT,
  rej_stage TEXT,
  cancel_by CHAR(8),
  cancel_at BIGINT
);

CREATE INDEX IF NOT EXISTS idx_entries_date ON entries(date);
CREATE INDEX IF NOT EXISTS idx_entries_room_date ON entries(room, date);

CREATE TABLE IF NOT EXISTS blocks (
  id TEXT PRIMARY KEY,
  mode TEXT NOT NULL CHECK (mode IN ('date', 'weekday')),
  date CHAR(10),
  dow INTEGER,
  room TEXT NOT NULL DEFAULT 'all',
  start_time CHAR(5),
  end_time CHAR(5),
  reason TEXT NOT NULL DEFAULT '',
  by_its CHAR(8) NOT NULL,
  at_ts BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS schedules (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  at_ts BIGINT NOT NULL,
  by_its CHAR(8) NOT NULL,
  from_date CHAR(10),
  to_date CHAR(10),
  rows_json JSONB NOT NULL DEFAULT '[]'::jsonb
);
