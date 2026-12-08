import type { FastifyInstance } from 'fastify'
import { z } from 'zod'
import type { Deps } from '../deps.js'
import { AppError } from '../errors.js'
import { parse } from './helpers.js'

const listQuery = z.object({ status: z.enum(['active', 'past', 'all']).default('all') })
const idParams = z.object({ id: z.coerce.number().int().min(1) })
const ackBody = z.object({ by: z.string().trim().min(1).max(64) })

export function alertRoutes(app: FastifyInstance, { store, bus }: Deps): void {
  app.get('/api/alerts', async (req) => ({ alerts: store.alerts.list(parse(listQuery, req.query).status) }))

  app.post('/api/alerts/:id/ack', async (req) => {
    const { id } = parse(idParams, req.params)
    const { by } = parse(ackBody, req.body)
    const alert = store.alerts.get(id)
    if (!alert) throw new AppError(404, 'alert_not_found', 'Alert not found')
    if (store.alerts.acknowledge(id, by, Date.now())) {
      bus.emit('alerts', null)
    }
    return store.alerts.get(id)
  })
}
