import type { FastifyInstance } from 'fastify'
import { z } from 'zod'
import { buildCsv } from '../csv.js'
import type { Deps } from '../deps.js'
import { AppError } from '../errors.js'
import { DAY_MS, istDateString } from '../time/ist.js'
import { parse, timeRange } from './helpers.js'

const MAX_RANGE_MS = 31 * DAY_MS
const query = z.object({ room: z.string().min(1).optional(), from: z.string().optional(), to: z.string().optional() })

export function exportRoutes(app: FastifyInstance, { store }: Deps): void {
  app.get('/api/export.csv', async (req, reply) => {
    const q = parse(query, req.query)
    const { from, to } = timeRange(q, Date.now(), DAY_MS)
    if (to - from > MAX_RANGE_MS) throw new AppError(400, 'validation_error', 'Export at most 31 days at a time')
    const rooms = q.room ? [store.rooms.get(q.room)] : store.rooms.list()
    const found = rooms.flatMap((r) => (r ? [r] : []))
    if (found.length === 0 && q.room) throw new AppError(404, 'room_not_found', 'Room not found')
    const name = `twinergy-${q.room ?? 'all'}-${istDateString(from)}_${istDateString(to - 1)}.csv`
    return reply
      .header('content-type', 'text/csv; charset=utf-8')
      .header('content-disposition', `attachment; filename="${name.replace(/[^\w.-]/g, '_')}"`)
      .send(buildCsv(store, found, from, to))
  })
}
