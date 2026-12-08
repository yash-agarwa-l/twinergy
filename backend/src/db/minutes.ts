import type { DatabaseSync } from 'node:sqlite'
import { IST_OFFSET_MS } from '../time/ist.js'
import { stmt } from './sql.js'

export interface MinuteDelta {
  co2?: number
  temperature?: number
  humidity?: number
  count?: number
  entries?: number
  exits?: number
  occupied?: boolean
  vacant?: boolean
}

export interface MinuteRow {
  t: number
  co2: number | null
  temperature: number | null
  humidity: number | null
  count: number | null
  countMax: number | null
}

export interface DayRow {
  day: number
  peakCount: number | null
  occupiedMinutes: number
  vacantMinutes: number
  avgCo2: number | null
  peakCo2: number | null
  highMinutes: number
}

export interface HourRow {
  bucket: number
  sum: number
  n: number
}

export function createMinutesRepo(db: DatabaseSync) {
  const upsert = stmt(
    db,
    `INSERT INTO room_minutes (room_id, t, co2_sum, co2_n, co2_max, temp_sum, hum_sum, count_sum, count_n, count_max,
       entries, exits, occ_n, vac_n)
     VALUES (:roomId, :t, :co2Sum, :co2N, :co2Max, :tempSum, :humSum, :countSum, :countN, :countMax, :entries, :exits,
       :occN, :vacN)
     ON CONFLICT (room_id, t) DO UPDATE SET co2_sum = co2_sum + excluded.co2_sum, co2_n = co2_n + excluded.co2_n,
       co2_max = MAX(co2_max, excluded.co2_max), temp_sum = temp_sum + excluded.temp_sum,
       hum_sum = hum_sum + excluded.hum_sum, count_sum = count_sum + excluded.count_sum,
       count_n = count_n + excluded.count_n, count_max = MAX(count_max, excluded.count_max),
       entries = entries + excluded.entries, exits = exits + excluded.exits, occ_n = occ_n + excluded.occ_n,
       vac_n = vac_n + excluded.vac_n`,
  )
  const range = stmt<MinuteRow>(
    db,
    `SELECT t, CASE WHEN co2_n > 0 THEN co2_sum / co2_n END AS co2, CASE WHEN co2_n > 0 THEN temp_sum / co2_n END AS temperature,
       CASE WHEN co2_n > 0 THEN hum_sum / co2_n END AS humidity, CASE WHEN count_n > 0 THEN count_sum / count_n END AS count,
       CASE WHEN count_n > 0 THEN count_max END AS countMax
     FROM room_minutes WHERE room_id = ? AND t >= ? AND t < ? ORDER BY t`,
  )
  const todayTotals = stmt<{ entries: number | null; exits: number | null }>(
    db,
    `SELECT SUM(entries) AS entries, SUM(exits) AS exits FROM room_minutes WHERE room_id = ? AND t >= ? AND t < ?`,
  )
  const co2Samples = stmt<{ co2: number }>(
    db,
    `SELECT co2_sum / co2_n AS co2 FROM room_minutes WHERE room_id = ? AND t >= ? AND t < ? AND co2_n > 0 ORDER BY co2`,
  )
  const days = stmt<DayRow>(
    db,
    `SELECT CAST((t + :off) / 86400000 AS INTEGER) AS day, CASE WHEN SUM(count_n) > 0 THEN MAX(count_max) END AS peakCount,
       SUM(CASE WHEN occ_n > vac_n THEN 1 ELSE 0 END) AS occupiedMinutes,
       SUM(CASE WHEN vac_n > 0 AND vac_n >= occ_n THEN 1 ELSE 0 END) AS vacantMinutes,
       CASE WHEN SUM(co2_n) > 0 THEN SUM(co2_sum) / SUM(co2_n) END AS avgCo2,
       CASE WHEN SUM(co2_n) > 0 THEN MAX(co2_max) END AS peakCo2,
       SUM(CASE WHEN co2_n > 0 AND co2_sum / co2_n > :high THEN 1 ELSE 0 END) AS highMinutes
     FROM room_minutes WHERE room_id = :roomId AND t >= :from AND t < :to GROUP BY day ORDER BY day`,
  )
  const hours = stmt<HourRow>(
    db,
    `SELECT CAST((t + :off) / 3600000 AS INTEGER) AS bucket, SUM(count_sum) AS sum, SUM(count_n) AS n FROM room_minutes
     WHERE room_id = :roomId AND t >= :from AND t < :to AND count_n > 0 GROUP BY bucket`,
  )
  const prune = stmt(db, `DELETE FROM room_minutes WHERE t < ?`)

  return {
    add(roomId: string, at: number, d: MinuteDelta): void {
      const withCo2 = d.co2 !== undefined
      const withCount = d.count !== undefined
      upsert.run({
        roomId,
        t: Math.floor(at / 60_000) * 60_000,
        co2Sum: d.co2 ?? 0,
        co2N: withCo2 ? 1 : 0,
        co2Max: d.co2 ?? 0,
        tempSum: d.temperature ?? 0,
        humSum: d.humidity ?? 0,
        countSum: d.count ?? 0,
        countN: withCount ? 1 : 0,
        countMax: d.count ?? 0,
        entries: d.entries ?? 0,
        exits: d.exits ?? 0,
        occN: d.occupied ? 1 : 0,
        vacN: d.vacant ? 1 : 0,
      })
    },
    range: (roomId: string, from: number, to: number) => range.all([roomId, from, to]),
    totals(roomId: string, from: number, to: number): { entries: number; exits: number } {
      const r = todayTotals.get([roomId, from, to])
      return { entries: r?.entries ?? 0, exits: r?.exits ?? 0 }
    },
    co2Samples: (roomId: string, from: number, to: number) => co2Samples.all([roomId, from, to]).map((r) => r.co2),
    days: (roomId: string, from: number, to: number, highPpm: number) =>
      days.all({ roomId, from, to, high: highPpm, off: IST_OFFSET_MS }),
    hours: (roomId: string, from: number, to: number) => hours.all({ roomId, from, to, off: IST_OFFSET_MS }),
    prune: (before: number) => prune.run([before]).changes,
  }
}
export type MinutesRepo = ReturnType<typeof createMinutesRepo>
