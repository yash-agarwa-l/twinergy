import type { DatabaseSync } from 'node:sqlite'
import type { RoomState } from '../types.js'
import { stmt } from './sql.js'

export interface RuntimeRow {
  roomId: string
  state: RoomState
  stateSince: number
  drifted: boolean
  reason: string
  co2Slope: number
  highSince: number | null
  evaluatedAt: number
}

interface Raw extends Omit<RuntimeRow, 'drifted'> {
  drifted: number
}

export function createRuntimeRepo(db: DatabaseSync) {
  const get = stmt<Raw>(
    db,
    `SELECT room_id AS roomId, state, state_since AS stateSince, drifted, reason, co2_slope AS co2Slope,
       high_since AS highSince, evaluated_at AS evaluatedAt FROM room_runtime WHERE room_id = ?`,
  )
  const save = stmt(
    db,
    `INSERT INTO room_runtime (room_id, state, state_since, drifted, reason, co2_slope, high_since, evaluated_at)
     VALUES (:roomId, :state, :stateSince, :drifted, :reason, :co2Slope, :highSince, :evaluatedAt)
     ON CONFLICT (room_id) DO UPDATE SET state = excluded.state, state_since = excluded.state_since,
       drifted = excluded.drifted, reason = excluded.reason, co2_slope = excluded.co2_slope,
       high_since = excluded.high_since, evaluated_at = excluded.evaluated_at`,
  )
  return {
    get(roomId: string): RuntimeRow | undefined {
      const r = get.get([roomId])
      return r && { ...r, drifted: r.drifted === 1 }
    },
    save: (r: RuntimeRow) => void save.run({ ...r, drifted: r.drifted ? 1 : 0 }),
  }
}
export type RuntimeRepo = ReturnType<typeof createRuntimeRepo>
