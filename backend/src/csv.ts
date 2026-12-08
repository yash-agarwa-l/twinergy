import type { RoomRow } from './db/rooms.js'
import type { Store } from './db/store.js'
import { formatIst } from './time/ist.js'

type Cell = string | number | null

const HEADER = ['time_ist', 'room', 'kind', 'device', 'co2_ppm', 'temperature_c', 'humidity_pct', 'entries', 'exits', 'count', 'event', 'detail']

/** Free text is neutralised against spreadsheet formulas, then quoted when it needs it. */
export function csvText(value: string): string {
  const safe = /^[=+\-@\t\r]/.test(value) ? `'${value}` : value
  return /[",\r\n]/.test(safe) ? `"${safe.replaceAll('"', '""')}"` : safe
}

const cell = (v: Cell): string => (v === null ? '' : typeof v === 'number' ? String(v) : csvText(v))

interface Row {
  t: number
  order: number
  cells: Cell[]
}

export function buildCsv(store: Store, rooms: RoomRow[], from: number, to: number): string {
  const rows: Row[] = []
  for (const room of rooms) {
    const at = (t: number) => formatIst(t)
    for (const r of store.air.forExport(room.id, from, to)) {
      rows.push({ t: r.t, order: 0, cells: [at(r.t), room.name, 'air', r.deviceId, r.co2, r.temperature, r.humidity, null, null, null, null, null] })
    }
    for (const s of store.counter.forExport(room.id, from, to)) {
      rows.push({ t: s.t, order: 1, cells: [at(s.t), room.name, 'counter', s.deviceId, null, null, null, s.entries, s.exits, Math.max(0, s.rawCount), null, null] })
    }
    for (const e of store.events.forExport(room.id, from, to)) {
      const t = Date.parse(e.at)
      rows.push({ t, order: 2, cells: [at(t), room.name, 'event', null, null, null, null, null, null, null, e.type, e.detail] })
    }
  }
  rows.sort((a, b) => a.t - b.t || a.order - b.order)
  const lines = [HEADER.join(',')]
  for (const row of rows) lines.push(row.cells.map(cell).join(','))
  return `${lines.join('\r\n')}\r\n`
}
