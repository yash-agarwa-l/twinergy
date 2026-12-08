import type { DatabaseSync } from 'node:sqlite'
import { stmt } from './sql.js'

export interface AirReadingRow {
  t: number
  co2: number
  temperature: number
  humidity: number
}

export interface NewAirReading {
  roomId: string
  deviceId: string
  receivedAt: number
  deviceTime: string | null
  timeSynced: boolean
  co2: number
  temperature: number
  humidity: number
  uptimeMs: number | null
}

export function createAirRepo(db: DatabaseSync) {
  const insert = stmt(
    db,
    `INSERT INTO air_readings (room_id, device_id, received_at, device_time, time_synced, co2_ppm, temperature_c,
       humidity_pct, uptime_ms) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
  const range = stmt<AirReadingRow>(
    db,
    `SELECT received_at AS t, co2_ppm AS co2, temperature_c AS temperature, humidity_pct AS humidity
     FROM air_readings WHERE room_id = ? AND received_at > ? AND received_at <= ? ORDER BY received_at`,
  )
  const latest = stmt<AirReadingRow>(
    db,
    `SELECT received_at AS t, co2_ppm AS co2, temperature_c AS temperature, humidity_pct AS humidity
     FROM air_readings WHERE room_id = ? AND received_at <= ? ORDER BY received_at DESC LIMIT 1`,
  )
  const csv = stmt<{ t: number; deviceId: string; co2: number; temperature: number; humidity: number; synced: number }>(
    db,
    `SELECT received_at AS t, device_id AS deviceId, co2_ppm AS co2, temperature_c AS temperature,
       humidity_pct AS humidity, time_synced AS synced
     FROM air_readings WHERE room_id = ? AND received_at >= ? AND received_at < ? ORDER BY received_at`,
  )
  const prune = stmt(db, `DELETE FROM air_readings WHERE received_at < ?`)

  return {
    insert(r: NewAirReading): void {
      insert.run([
        r.roomId,
        r.deviceId,
        r.receivedAt,
        r.deviceTime,
        r.timeSynced ? 1 : 0,
        r.co2,
        r.temperature,
        r.humidity,
        r.uptimeMs,
      ])
    },
    /** Readings in (from, to]. */
    between: (roomId: string, from: number, to: number) => range.all([roomId, from, to]),
    latest: (roomId: string, now: number) => latest.get([roomId, now]),
    forExport: (roomId: string, from: number, to: number) => csv.all([roomId, from, to]),
    prune: (before: number) => prune.run([before]).changes,
  }
}
export type AirRepo = ReturnType<typeof createAirRepo>
