import type { DatabaseSync } from 'node:sqlite'
import { flag, stmt } from './sql.js'

export interface CounterState {
  deviceId: string
  session: number
  carriedEntries: number
  carriedExits: number
  lastEntries: number
  lastExits: number
  restartNumber: number | null
  offset: number
  lastSnapshotAt: number
  /** JSON of the counts before the latest restart, kept so a duplicate-board finding can undo it */
  beforeRestart: string | null
}

export interface NewSnapshot {
  roomId: string
  deviceId: string
  receivedAt: number
  entries: number
  exits: number
  sensorReady: boolean
  baselineReady: boolean
  session: number
  rawCount: number
}

export interface SnapshotPoint {
  t: number
  rawCount: number
  /** 1 when the sensor worked and was calibrated, so the count can be trusted */
  usable: number
}

export const totalEntries = (s: CounterState): number => s.carriedEntries + s.lastEntries
export const totalExits = (s: CounterState): number => s.carriedExits + s.lastExits
export const rawCountOf = (s: CounterState): number => totalEntries(s) - totalExits(s) - s.offset

const STATE_COLUMNS = `device_id AS deviceId, session, carried_entries AS carriedEntries, carried_exits AS carriedExits,
  last_entries AS lastEntries, last_exits AS lastExits, restart_number AS restartNumber, count_offset AS offset,
  last_snapshot_at AS lastSnapshotAt, before_restart AS beforeRestart`

export function createCounterRepo(db: DatabaseSync) {
  const get = stmt<CounterState>(db, `SELECT ${STATE_COLUMNS} FROM counter_state WHERE device_id = ?`)
  const save = stmt(
    db,
    `INSERT INTO counter_state (device_id, session, carried_entries, carried_exits, last_entries, last_exits,
       restart_number, count_offset, last_snapshot_at, before_restart)
     VALUES (:deviceId, :session, :carriedEntries, :carriedExits, :lastEntries, :lastExits, :restartNumber, :offset,
       :lastSnapshotAt, :beforeRestart)
     ON CONFLICT (device_id) DO UPDATE SET session = excluded.session, carried_entries = excluded.carried_entries,
       carried_exits = excluded.carried_exits, last_entries = excluded.last_entries, last_exits = excluded.last_exits,
       restart_number = excluded.restart_number, count_offset = excluded.count_offset,
       last_snapshot_at = excluded.last_snapshot_at, before_restart = excluded.before_restart`,
  )
  const insert = stmt(
    db,
    `INSERT INTO counter_snapshots (room_id, device_id, received_at, entries, exits, sensor_ready, baseline_ready,
       session, raw_count) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
  const between = stmt<SnapshotPoint>(
    db,
    `SELECT received_at AS t, raw_count AS rawCount, sensor_ready AND baseline_ready AS usable FROM counter_snapshots
     WHERE room_id = ? AND received_at >= ? AND received_at < ? ORDER BY received_at`,
  )
  const lastBefore = stmt<SnapshotPoint>(
    db,
    `SELECT received_at AS t, raw_count AS rawCount, sensor_ready AND baseline_ready AS usable FROM counter_snapshots
     WHERE room_id = ? AND received_at < ? ORDER BY received_at DESC LIMIT 1`,
  )
  const lastPositive = stmt<{ t: number | null }>(
    db,
    `SELECT MAX(received_at) AS t FROM counter_snapshots
     WHERE room_id = ? AND received_at >= ? AND received_at <= ? AND raw_count >= 1`,
  )
  const firstAfter = stmt<{ t: number | null }>(
    db,
    `SELECT MIN(received_at) AS t FROM counter_snapshots WHERE room_id = ? AND received_at > ? AND received_at <= ?`,
  )
  const firstFrom = stmt<{ t: number | null }>(
    db,
    `SELECT MIN(received_at) AS t FROM counter_snapshots WHERE room_id = ? AND received_at >= ? AND received_at <= ?`,
  )
  const countBefore = stmt<{ rawCount: number }>(
    db,
    `SELECT raw_count AS rawCount FROM counter_snapshots WHERE room_id = ? AND received_at < ?
     ORDER BY received_at DESC LIMIT 1`,
  )
  const csv = stmt<{ t: number; deviceId: string; entries: number; exits: number; rawCount: number }>(
    db,
    `SELECT received_at AS t, device_id AS deviceId, entries, exits, raw_count AS rawCount FROM counter_snapshots
     WHERE room_id = ? AND received_at >= ? AND received_at < ? ORDER BY received_at`,
  )
  const prune = stmt(db, `DELETE FROM counter_snapshots WHERE received_at < ?`)

  return {
    get: (deviceId: string) => get.get([deviceId]),
    save: (s: CounterState) => void save.run({ ...s }),
    insertSnapshot(s: NewSnapshot): void {
      insert.run([
        s.roomId,
        s.deviceId,
        s.receivedAt,
        s.entries,
        s.exits,
        flag(s.sensorReady),
        flag(s.baselineReady),
        s.session,
        s.rawCount,
      ])
    },
    snapshotsBetween: (roomId: string, from: number, to: number) => between.all([roomId, from, to]),
    snapshotBefore: (roomId: string, t: number) => lastBefore.get([roomId, t]),
    /**
     * When the count last became <= 0, looking back at most windowMs: the result is clipped to the window start
     * (meaning "zero for the whole window"), so the cost does not grow with how long the room has been empty.
     */
    zeroSince(roomId: string, now: number, windowMs: number): number | null {
      const start = now - windowMs
      const positive = lastPositive.get([roomId, start, now])?.t ?? null
      if (positive !== null) return firstAfter.get([roomId, positive, now])?.t ?? null
      const before = countBefore.get([roomId, start])
      if (before) return before.rawCount >= 1 ? (firstFrom.get([roomId, start, now])?.t ?? null) : start
      return firstFrom.get([roomId, start, now])?.t ?? null
    },
    forExport: (roomId: string, from: number, to: number) => csv.all([roomId, from, to]),
    prune: (before: number) => prune.run([before]).changes,
  }
}
export type CounterRepo = ReturnType<typeof createCounterRepo>
