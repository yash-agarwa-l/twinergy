import type { DatabaseSync } from 'node:sqlite'
import { DEFAULT_THRESHOLDS, type Thresholds } from '../types.js'
import { stmt } from './sql.js'

export interface RoomRow {
  id: string
  hostel: string
  floor: number
  name: string
  capacity: number
  thresholds: Thresholds
}

interface Raw {
  id: string
  hostel: string
  floor: number
  name: string
  capacity: number
  co2ElevatedPpm: number
  co2HighPpm: number
  staleAfterSec: number
  offlineAfterSec: number
  vacancyTimeoutMin: number
  co2RisePpmPer5Min: number
  driftMarginPpm: number
  driftWindowMin: number
}

const COLUMNS = `id, hostel, floor, name, capacity,
  co2_elevated_ppm AS co2ElevatedPpm, co2_high_ppm AS co2HighPpm, stale_after_sec AS staleAfterSec,
  offline_after_sec AS offlineAfterSec, vacancy_timeout_min AS vacancyTimeoutMin,
  co2_rise_ppm AS co2RisePpmPer5Min, drift_margin_ppm AS driftMarginPpm, drift_window_min AS driftWindowMin`

function map(r: Raw): RoomRow {
  return {
    id: r.id,
    hostel: r.hostel,
    floor: r.floor,
    name: r.name,
    capacity: r.capacity,
    thresholds: {
      co2ElevatedPpm: r.co2ElevatedPpm,
      co2HighPpm: r.co2HighPpm,
      staleAfterSec: r.staleAfterSec,
      offlineAfterSec: r.offlineAfterSec,
      vacancyTimeoutMin: r.vacancyTimeoutMin,
      co2RisePpmPer5Min: r.co2RisePpmPer5Min,
      driftMarginPpm: r.driftMarginPpm,
      driftWindowMin: r.driftWindowMin,
    },
  }
}

export function createRoomsRepo(db: DatabaseSync) {
  const list = stmt<Raw>(db, `SELECT ${COLUMNS} FROM rooms ORDER BY hostel, floor, name`)
  const get = stmt<Raw>(db, `SELECT ${COLUMNS} FROM rooms WHERE id = ?`)
  const byName = stmt<Raw>(db, `SELECT ${COLUMNS} FROM rooms WHERE hostel = ? AND name = ?`)
  const insert = stmt(
    db,
    `INSERT INTO rooms (id, hostel, floor, name, capacity, created_at) VALUES (?, ?, ?, ?, ?, ?)`,
  )
  const update = stmt(
    db,
    `UPDATE rooms SET capacity = :capacity, co2_elevated_ppm = :co2ElevatedPpm, co2_high_ppm = :co2HighPpm,
       stale_after_sec = :staleAfterSec, offline_after_sec = :offlineAfterSec, vacancy_timeout_min = :vacancyTimeoutMin,
       co2_rise_ppm = :co2RisePpmPer5Min, drift_margin_ppm = :driftMarginPpm, drift_window_min = :driftWindowMin
     WHERE id = :id`,
  )

  return {
    list: (): RoomRow[] => list.all().map(map),
    get(id: string): RoomRow | undefined {
      const r = get.get([id])
      return r && map(r)
    },
    findByName(hostel: string, name: string): RoomRow | undefined {
      const r = byName.get([hostel, name])
      return r && map(r)
    },
    insert(room: { id: string; hostel: string; floor: number; name: string; capacity: number }, now: number): void {
      insert.run([room.id, room.hostel, room.floor, room.name, room.capacity, now])
    },
    update(id: string, capacity: number, t: Thresholds): void {
      update.run({ id, capacity, ...t })
    },
    defaults: DEFAULT_THRESHOLDS,
  }
}
export type RoomsRepo = ReturnType<typeof createRoomsRepo>
