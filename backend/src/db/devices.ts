import type { DatabaseSync } from 'node:sqlite'
import type { DeviceType } from '../types.js'
import { flag, stmt } from './sql.js'

export interface DeviceRow {
  deviceId: string
  type: DeviceType
  roomId: string | null
  everAssigned: number
  firmware: string | null
  rssi: number | null
  firstSeen: number
  lastSeen: number
  uptimeMs: number | null
  prevSeen: number | null
  prevUptimeMs: number | null
  rejectedSeen: number | null
  rejectedUptimeMs: number | null
  timeSynced: number | null
  sensorReady: number | null
  baselineReady: number | null
  calibrationSuspect: number
  lastPayload: string | null
  dupLastAt: number | null
  offlineReported: number
}

interface Observed {
  receivedAt: number
  uptimeMs: number
}

export interface SeenUpdate {
  lastSeen: number
  uptimeMs: number | null
  rssi: number | null
  firmware: string | null
  timeSynced: boolean | null
  sensorReady: boolean | null
  baselineReady: boolean | null
  lastPayload: string
}

const COLUMNS = `device_id AS deviceId, type, room_id AS roomId, ever_assigned AS everAssigned, firmware, rssi,
  first_seen AS firstSeen, last_seen AS lastSeen, uptime_ms AS uptimeMs, prev_seen AS prevSeen,
  prev_uptime_ms AS prevUptimeMs, rejected_seen AS rejectedSeen,
  rejected_uptime_ms AS rejectedUptimeMs, time_synced AS timeSynced, sensor_ready AS sensorReady,
  baseline_ready AS baselineReady, calibration_suspect AS calibrationSuspect, last_payload AS lastPayload,
  dup_last_at AS dupLastAt, offline_reported AS offlineReported`

export function createDevicesRepo(db: DatabaseSync) {
  const get = stmt<DeviceRow>(db, `SELECT ${COLUMNS} FROM devices WHERE device_id = ?`)
  const list = stmt<DeviceRow>(db, `SELECT ${COLUMNS} FROM devices ORDER BY device_id`)
  const forRoom = stmt<DeviceRow>(db, `SELECT ${COLUMNS} FROM devices WHERE room_id = ?`)
  const unassigned = stmt<DeviceRow>(db, `SELECT ${COLUMNS} FROM devices WHERE room_id IS NULL`)
  const countUnassigned = stmt<{ n: number }>(db, `SELECT COUNT(*) AS n FROM devices WHERE room_id IS NULL`)
  const insert = stmt(
    db,
    `INSERT INTO devices (device_id, type, first_seen, last_seen) VALUES (?, ?, ?, ?)`,
  )
  const seen = stmt(
    db,
    `UPDATE devices SET last_seen = :lastSeen, uptime_ms = :uptimeMs, rssi = COALESCE(:rssi, rssi),
       firmware = COALESCE(:firmware, firmware), time_synced = :timeSynced, sensor_ready = :sensorReady,
       baseline_ready = :baselineReady, last_payload = :lastPayload WHERE device_id = :id`,
  )
  const setRoom = stmt(
    db,
    `UPDATE devices SET room_id = :roomId, ever_assigned = CASE WHEN :roomId IS NULL THEN ever_assigned ELSE 1 END
     WHERE device_id = :id`,
  )
  const setChain = stmt(
    db,
    `UPDATE devices SET prev_seen = ?, prev_uptime_ms = ?, rejected_seen = ?, rejected_uptime_ms = ? WHERE device_id = ?`,
  )
  const setDup = stmt(db, `UPDATE devices SET dup_last_at = ? WHERE device_id = ?`)
  const setOffline = stmt(db, `UPDATE devices SET offline_reported = ? WHERE device_id = ?`)
  const setSuspect = stmt(db, `UPDATE devices SET calibration_suspect = ? WHERE device_id = ?`)
  const addRestart = stmt(db, `INSERT INTO device_restarts (device_id, at) VALUES (?, ?)`)
  const dropRestart = stmt(
    db,
    `DELETE FROM device_restarts WHERE rowid = (SELECT MAX(rowid) FROM device_restarts WHERE device_id = ?)`,
  )
  const pruneRestarts = stmt(db, `DELETE FROM device_restarts WHERE at < ?`)
  const restarts = stmt<{ n: number }>(db, `SELECT COUNT(*) AS n FROM device_restarts WHERE device_id = ? AND at > ?`)
  const expired = stmt<{ deviceId: string }>(
    db,
    `SELECT device_id AS deviceId FROM devices WHERE ever_assigned = 0 AND room_id IS NULL AND last_seen < ?`,
  )
  const remove = stmt(db, `DELETE FROM devices WHERE device_id = ?`)
  const removeState = stmt(db, `DELETE FROM counter_state WHERE device_id = ?`)
  const removeRestarts = stmt(db, `DELETE FROM device_restarts WHERE device_id = ?`)

  return {
    get: (id: string) => get.get([id]),
    list: () => list.all(),
    forRoom: (roomId: string) => forRoom.all([roomId]),
    unassigned: () => unassigned.all(),
    countUnassigned: () => countUnassigned.get()?.n ?? 0,
    insert: (id: string, type: DeviceType, now: number) => void insert.run([id, type, now, now]),
    recordSeen(id: string, u: SeenUpdate): void {
      seen.run({
        id,
        lastSeen: u.lastSeen,
        uptimeMs: u.uptimeMs,
        rssi: u.rssi,
        firmware: u.firmware,
        timeSynced: flag(u.timeSynced),
        sensorReady: flag(u.sensorReady),
        baselineReady: flag(u.baselineReady),
        lastPayload: u.lastPayload,
      })
    },
    setRoom: (id: string, roomId: string | null) => void setRoom.run({ id, roomId }),
    setChain: (id: string, prev: Observed | null, rejected: Observed | null) =>
      void setChain.run([prev?.receivedAt ?? null, prev?.uptimeMs ?? null, rejected?.receivedAt ?? null, rejected?.uptimeMs ?? null, id]),
    setDup: (id: string, at: number) => void setDup.run([at, id]),
    setOfflineReported: (id: string, v: boolean) => void setOffline.run([v ? 1 : 0, id]),
    setCalibrationSuspect: (id: string, v: boolean) => void setSuspect.run([v ? 1 : 0, id]),
    addRestart: (id: string, at: number) => void addRestart.run([id, at]),
    dropLastRestart: (id: string) => void dropRestart.run([id]),
    pruneRestarts: (before: number) => pruneRestarts.run([before]).changes,
    restartsSince: (id: string, since: number) => restarts.get([id, since])?.n ?? 0,
    expireNeverAssigned(cutoff: number): string[] {
      const ids = expired.all([cutoff]).map((r) => r.deviceId)
      for (const id of ids) {
        removeState.run([id])
        removeRestarts.run([id])
        remove.run([id])
      }
      return ids
    },
  }
}
export type DevicesRepo = ReturnType<typeof createDevicesRepo>
