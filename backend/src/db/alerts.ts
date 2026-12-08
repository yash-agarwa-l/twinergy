import type { DatabaseSync } from 'node:sqlite'
import type { Alert, AlertType } from '../types.js'
import { stmt } from './sql.js'

interface Raw {
  id: number
  roomId: string | null
  roomName: string | null
  deviceId: string | null
  type: AlertType
  message: string
  startedAt: number
  endedAt: number | null
  acknowledgedBy: string | null
  acknowledgedAt: number | null
}

export interface OpenAlert {
  id: number
  roomId: string | null
  deviceId: string | null
  type: AlertType
}

export interface NewAlert {
  roomId: string | null
  deviceId: string | null
  type: AlertType
  message: string
  at: number
}

const SELECT = `SELECT a.id, a.room_id AS roomId, r.name AS roomName, a.device_id AS deviceId, a.type, a.message,
  a.started_at AS startedAt, a.ended_at AS endedAt, a.acknowledged_by AS acknowledgedBy,
  a.acknowledged_at AS acknowledgedAt FROM alerts a LEFT JOIN rooms r ON r.id = a.room_id`

const iso = (t: number | null): string | null => (t === null ? null : new Date(t).toISOString())

const toAlert = (r: Raw): Alert => ({
  id: r.id,
  roomId: r.roomId,
  roomName: r.roomName,
  deviceId: r.deviceId,
  type: r.type,
  message: r.message,
  startedAt: new Date(r.startedAt).toISOString(),
  endedAt: iso(r.endedAt),
  acknowledgedBy: r.acknowledgedBy,
  acknowledgedAt: iso(r.acknowledgedAt),
})

export function createAlertsRepo(db: DatabaseSync) {
  const open = stmt(
    db,
    `INSERT OR IGNORE INTO alerts (room_id, device_id, type, message, started_at) VALUES (?, ?, ?, ?, ?)`,
  )
  const close = stmt(db, `UPDATE alerts SET ended_at = ? WHERE id = ? AND ended_at IS NULL`)
  const openInRoom = stmt<OpenAlert>(
    db,
    `SELECT id, room_id AS roomId, device_id AS deviceId, type FROM alerts WHERE ended_at IS NULL AND room_id = ?`,
  )
  const openNoRoom = stmt<OpenAlert>(
    db,
    `SELECT id, room_id AS roomId, device_id AS deviceId, type FROM alerts WHERE ended_at IS NULL AND room_id IS NULL`,
  )
  const orphaned = stmt<OpenAlert>(
    db,
    `SELECT id, room_id AS roomId, device_id AS deviceId, type FROM alerts
     WHERE ended_at IS NULL AND room_id IS NOT NULL AND room_id NOT IN (SELECT id FROM rooms)`,
  )
  const byId = stmt<Raw>(db, `${SELECT} WHERE a.id = ?`)
  const listAll = stmt<Raw>(db, `${SELECT} ORDER BY a.started_at DESC, a.id DESC LIMIT 200`)
  const listActive = stmt<Raw>(
    db,
    `${SELECT} WHERE a.ended_at IS NULL ORDER BY a.started_at DESC, a.id DESC LIMIT 200`,
  )
  const listPast = stmt<Raw>(
    db,
    `${SELECT} WHERE a.ended_at IS NOT NULL ORDER BY a.started_at DESC, a.id DESC LIMIT 200`,
  )
  const ack = stmt(db, `UPDATE alerts SET acknowledged_by = ?, acknowledged_at = ? WHERE id = ? AND acknowledged_by IS NULL`)
  const countRoom = stmt<{ n: number }>(db, `SELECT COUNT(*) AS n FROM alerts WHERE ended_at IS NULL AND room_id = ?`)
  const countAll = stmt<{ n: number }>(db, `SELECT COUNT(*) AS n FROM alerts WHERE ended_at IS NULL`)
  const closeForDevice = stmt(db, `UPDATE alerts SET ended_at = ? WHERE ended_at IS NULL AND device_id = ?`)

  return {
    /** Returns the new id, or null when the same condition already has an open alert. */
    open(a: NewAlert): number | null {
      const r = open.run([a.roomId, a.deviceId, a.type, a.message, a.at])
      return r.changes > 0 ? r.lastInsertRowid : null
    },
    close: (id: number, at: number) => void close.run([at, id]),
    openForScope: (roomId: string | null): OpenAlert[] => (roomId === null ? openNoRoom.all() : openInRoom.all([roomId])),
    orphaned: () => orphaned.all(),
    get(id: number): Alert | undefined {
      const r = byId.get([id])
      return r && toAlert(r)
    },
    list(status: 'active' | 'past' | 'all'): Alert[] {
      const rows = status === 'active' ? listActive.all() : status === 'past' ? listPast.all() : listAll.all()
      return rows.map(toAlert)
    },
    acknowledge: (id: number, by: string, at: number) => ack.run([by, at, id]).changes > 0,
    countActive: (roomId: string) => countRoom.get([roomId])?.n ?? 0,
    countActiveAll: () => countAll.get()?.n ?? 0,
    closeForDevice: (deviceId: string, at: number) => void closeForDevice.run([at, deviceId]),
  }
}
export type AlertsRepo = ReturnType<typeof createAlertsRepo>
