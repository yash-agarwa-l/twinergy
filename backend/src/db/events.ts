import type { DatabaseSync } from 'node:sqlite'
import type { EventType, RoomEvent } from '../types.js'
import { stmt } from './sql.js'

interface Raw {
  id: number
  roomId: string
  at: number
  type: EventType
  detail: string
}

export interface EventQuery {
  roomId: string
  from: number
  to: number
  limit: number
  before: number | null
  types: EventType[] | null
}

const COLUMNS = `id, room_id AS roomId, at, type, detail`

export const toEvent = (r: Raw): RoomEvent => ({
  id: r.id,
  roomId: r.roomId,
  at: new Date(r.at).toISOString(),
  type: r.type,
  detail: r.detail,
})

export function createEventsRepo(db: DatabaseSync) {
  const insert = stmt(db, `INSERT INTO room_events (room_id, at, type, detail) VALUES (?, ?, ?, ?)`)
  const query = stmt<Raw>(
    db,
    `SELECT ${COLUMNS} FROM room_events WHERE room_id = :roomId AND at >= :from AND at < :to AND id < :before
       AND (:types IS NULL OR instr(:types, '|' || type || '|') > 0) ORDER BY id DESC LIMIT :limit`,
  )
  const lastOfType = stmt<{ t: number | null }>(
    db,
    `SELECT MAX(at) AS t FROM room_events WHERE room_id = ? AND type = ? AND at <= ?`,
  )
  const csv = stmt<Raw>(
    db,
    `SELECT ${COLUMNS} FROM room_events WHERE room_id = ? AND at >= ? AND at < ? ORDER BY id`,
  )
  const prune = stmt(db, `DELETE FROM room_events WHERE at < ?`)

  return {
    insert(roomId: string, at: number, type: EventType, detail: string): RoomEvent {
      const { lastInsertRowid } = insert.run([roomId, at, type, detail])
      return { id: lastInsertRowid, roomId, at: new Date(at).toISOString(), type, detail }
    },
    query(q: EventQuery): RoomEvent[] {
      return query
        .all({
          roomId: q.roomId,
          from: q.from,
          to: q.to,
          before: q.before ?? Number.MAX_SAFE_INTEGER,
          types: q.types ? `|${q.types.join('|')}|` : null,
          limit: q.limit,
        })
        .map(toEvent)
    },
    lastCrossing(roomId: string, now: number): number | null {
      const e = lastOfType.get([roomId, 'entry', now])?.t ?? null
      const x = lastOfType.get([roomId, 'exit', now])?.t ?? null
      return e === null ? x : x === null ? e : Math.max(e, x)
    },
    forExport: (roomId: string, from: number, to: number) => csv.all([roomId, from, to]).map(toEvent),
    prune: (before: number) => prune.run([before]).changes,
  }
}
export type EventsRepo = ReturnType<typeof createEventsRepo>
