import type { FastifyInstance } from 'fastify'
import type { Deps } from '../deps.js'
import { AppError } from '../errors.js'
import { ingestAir } from '../ingest/air.js'
import { ingestCounter } from '../ingest/counter.js'
import { airPayload, counterPayload } from '../ingest/schemas.js'
import { parse, requireKey } from './helpers.js'

export function deviceRoutes(app: FastifyInstance, { config, store, engine }: Deps): void {
  const auth = { preHandler: requireKey(config.deviceApiKey, 'x-device-key') }

  app.post('/api/sensor-data', auth, async (req) => {
    const body = parse(airPayload, req.body)
    if (ingestAir(store, engine, body, Date.now()).rejected) {
      throw new AppError(409, 'duplicate_device', `Another board is already sending as ${body.device_id}`)
    }
    return { ok: true }
  })

  app.post('/api/counter-data', auth, async (req) => {
    const body = parse(counterPayload, req.body)
    const result = ingestCounter(
      store,
      engine,
      {
        deviceId: body.device_id,
        entries: body.entries,
        exits: body.exits,
        sensorReady: body.sensor_ready,
        baselineReady: body.baseline_ready,
        uptimeMs: body.uptime_ms,
        restartNumber: body.restart_number ?? null,
        rssi: body.rssi ?? null,
        firmware: body.firmware ?? null,
        payload: body,
      },
      Date.now(),
    )
    if (result.rejected) throw new AppError(409, 'duplicate_device', `Another board is already sending as ${body.device_id}`)
    return { ok: true }
  })
}
