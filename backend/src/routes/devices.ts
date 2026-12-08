import type { FastifyInstance } from 'fastify'
import { z } from 'zod'
import type { Deps } from '../deps.js'
import { toDevice, toDeviceDetail } from '../engine/snapshot.js'
import { AppError } from '../errors.js'
import { assignDevice } from '../ops.js'
import { DEFAULT_THRESHOLDS, type Device } from '../types.js'
import { parse, requireKey } from './helpers.js'

const idParams = z.object({ deviceId: z.string().min(1) })
const assign = z.object({ roomId: z.string().min(1).nullable() })

export function deviceListRoutes(app: FastifyInstance, { config, store, engine }: Deps): void {
  const admin = { preHandler: requireKey(config.adminKey, 'x-admin-key') }

  function view(deviceId: string, now: number): Device {
    const row = store.devices.get(deviceId)
    if (!row) throw new AppError(404, 'device_not_found', 'Device not found')
    const room = row.roomId ? store.rooms.get(row.roomId) : undefined
    return toDevice(store, row, room?.name ?? null, room?.thresholds ?? DEFAULT_THRESHOLDS, now)
  }

  app.get('/api/devices', async () => {
    const now = Date.now()
    return { serverTime: new Date(now).toISOString(), devices: store.devices.list().map((d) => view(d.deviceId, now)) }
  })

  app.get('/api/devices/:deviceId', async (req) => {
    const { deviceId } = parse(idParams, req.params)
    const row = store.devices.get(deviceId)
    if (!row) throw new AppError(404, 'device_not_found', 'Device not found')
    const room = row.roomId ? store.rooms.get(row.roomId) : undefined
    return toDeviceDetail(store, row, room, Date.now(), DEFAULT_THRESHOLDS)
  })

  app.put('/api/devices/:deviceId', admin, async (req) => {
    const { deviceId } = parse(idParams, req.params)
    const { roomId } = parse(assign, req.body)
    assignDevice(store, engine, deviceId, roomId, Date.now())
    return view(deviceId, Date.now())
  })
}
