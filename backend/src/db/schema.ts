export const SCHEMA = `
CREATE TABLE IF NOT EXISTS rooms (
  id TEXT PRIMARY KEY,
  hostel TEXT NOT NULL,
  floor INTEGER NOT NULL,
  name TEXT NOT NULL,
  capacity INTEGER NOT NULL,
  co2_elevated_ppm INTEGER NOT NULL DEFAULT 800,
  co2_high_ppm INTEGER NOT NULL DEFAULT 1200,
  stale_after_sec INTEGER NOT NULL DEFAULT 15,
  offline_after_sec INTEGER NOT NULL DEFAULT 60,
  vacancy_timeout_min INTEGER NOT NULL DEFAULT 10,
  co2_rise_ppm INTEGER NOT NULL DEFAULT 30,
  drift_margin_ppm INTEGER NOT NULL DEFAULT 100,
  drift_window_min INTEGER NOT NULL DEFAULT 30,
  created_at INTEGER NOT NULL,
  UNIQUE (hostel, name)
);

CREATE TABLE IF NOT EXISTS devices (
  device_id TEXT PRIMARY KEY,
  type TEXT NOT NULL CHECK (type IN ('air', 'counter')),
  room_id TEXT,
  ever_assigned INTEGER NOT NULL DEFAULT 0,
  firmware TEXT,
  rssi REAL,
  first_seen INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  uptime_ms INTEGER,
  prev_seen INTEGER,
  prev_uptime_ms INTEGER,
  rejected_seen INTEGER,
  rejected_uptime_ms INTEGER,
  time_synced INTEGER,
  sensor_ready INTEGER,
  baseline_ready INTEGER,
  calibration_suspect INTEGER NOT NULL DEFAULT 0,
  last_payload TEXT,
  dup_last_at INTEGER,
  offline_reported INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS devices_room_type ON devices (room_id, type) WHERE room_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS device_restarts (
  device_id TEXT NOT NULL,
  at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS device_restarts_idx ON device_restarts (device_id, at);

CREATE TABLE IF NOT EXISTS air_readings (
  id INTEGER PRIMARY KEY,
  room_id TEXT NOT NULL,
  device_id TEXT NOT NULL,
  received_at INTEGER NOT NULL,
  device_time TEXT,
  time_synced INTEGER NOT NULL,
  co2_ppm REAL NOT NULL,
  temperature_c REAL NOT NULL,
  humidity_pct REAL NOT NULL,
  uptime_ms INTEGER
);
CREATE INDEX IF NOT EXISTS air_readings_room ON air_readings (room_id, received_at);

CREATE TABLE IF NOT EXISTS counter_state (
  device_id TEXT PRIMARY KEY,
  session INTEGER NOT NULL DEFAULT 1,
  carried_entries INTEGER NOT NULL DEFAULT 0,
  carried_exits INTEGER NOT NULL DEFAULT 0,
  last_entries INTEGER NOT NULL DEFAULT 0,
  last_exits INTEGER NOT NULL DEFAULT 0,
  restart_number INTEGER,
  count_offset INTEGER NOT NULL DEFAULT 0,
  last_snapshot_at INTEGER NOT NULL DEFAULT 0,
  before_restart TEXT
);

CREATE TABLE IF NOT EXISTS counter_snapshots (
  id INTEGER PRIMARY KEY,
  room_id TEXT NOT NULL,
  device_id TEXT NOT NULL,
  received_at INTEGER NOT NULL,
  entries INTEGER NOT NULL,
  exits INTEGER NOT NULL,
  sensor_ready INTEGER NOT NULL,
  baseline_ready INTEGER NOT NULL,
  session INTEGER NOT NULL,
  raw_count INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS counter_snapshots_room ON counter_snapshots (room_id, received_at);

CREATE TABLE IF NOT EXISTS room_events (
  id INTEGER PRIMARY KEY,
  room_id TEXT NOT NULL,
  at INTEGER NOT NULL,
  type TEXT NOT NULL,
  detail TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS room_events_room ON room_events (room_id, id);
CREATE INDEX IF NOT EXISTS room_events_type ON room_events (room_id, type, at);
CREATE INDEX IF NOT EXISTS room_events_at ON room_events (at);

CREATE TABLE IF NOT EXISTS room_runtime (
  room_id TEXT PRIMARY KEY,
  state TEXT NOT NULL,
  state_since INTEGER NOT NULL,
  drifted INTEGER NOT NULL,
  reason TEXT NOT NULL,
  co2_slope REAL NOT NULL,
  high_since INTEGER,
  evaluated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS room_minutes (
  room_id TEXT NOT NULL,
  t INTEGER NOT NULL,
  co2_sum REAL NOT NULL DEFAULT 0,
  co2_n INTEGER NOT NULL DEFAULT 0,
  co2_max REAL NOT NULL DEFAULT 0,
  temp_sum REAL NOT NULL DEFAULT 0,
  hum_sum REAL NOT NULL DEFAULT 0,
  count_sum REAL NOT NULL DEFAULT 0,
  count_n INTEGER NOT NULL DEFAULT 0,
  count_max INTEGER NOT NULL DEFAULT 0,
  entries INTEGER NOT NULL DEFAULT 0,
  exits INTEGER NOT NULL DEFAULT 0,
  occ_n INTEGER NOT NULL DEFAULT 0,
  vac_n INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (room_id, t)
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS alerts (
  id INTEGER PRIMARY KEY,
  room_id TEXT,
  device_id TEXT,
  type TEXT NOT NULL,
  message TEXT NOT NULL,
  started_at INTEGER NOT NULL,
  ended_at INTEGER,
  acknowledged_by TEXT,
  acknowledged_at INTEGER
);
CREATE UNIQUE INDEX IF NOT EXISTS alerts_open_unique
  ON alerts (COALESCE(room_id, ''), COALESCE(device_id, ''), type) WHERE ended_at IS NULL;
CREATE INDEX IF NOT EXISTS alerts_started ON alerts (started_at);
`
