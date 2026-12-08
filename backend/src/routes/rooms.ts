import type { FastifyInstance } from 'fastify'
import { z } from 'zod'
import type { RoomRow } from '../db/rooms.js'
import type { Deps } from '../deps.js'
import { AppError } from '../errors.js'
import { buildDaily, buildHeatmap, buildHistory } from '../history.js'
import { resetCount } from '../ops.js'
import { DAY_MS } from '../time/ist.js'
import { deviceStatusOf } from '../engine/status.js'
import { DEFAULT_THRESHOLDS, type RoomSnapshot, type Thresholds } from '../types.js'
import { parse, requireKey, timeRange } from './helpers.js'

const createRoom = z.object({
  hostel: z.string().trim().min(1).max(64),
  floor: z.number().int().min(-5).max(100),
  name: z.string().trim().min(1).max(64),
  capacity: z.number().int().min(1).max(10_000),
})

const thresholdPatch = z
  .object({
    capacity: z.number().int().min(1).max(10_000),
    co2ElevatedPpm: z.number().int().min(300).max(10_000),
    co2HighPpm: z.number().int().min(300).max(10_000),
    staleAfterSec: z.number().int().min(1).max(3600),
    offlineAfterSec: z.number().int().min(2).max(86_400),
    vacancyTimeoutMin: z.number().int().min(1).max(240),
    co2RisePpmPer5Min: z.number().int().min(1).max(1000),
    driftMarginPpm: z.number().int().min(0).max(2000),
    driftWindowMin: z.number().int().min(5).max(240),
  })
  .partial()
  .strict()

const rangeQuery = z.object({ from: z.string().optional(), to: z.string().optional() })
const historyQuery = rangeQuery.extend({ step: z.coerce.number().int().min(1).optional() })
const eventsQuery = rangeQuery.extend({
  limit: z.coerce.number().int().min(1).max(100).default(100),
  before: z.coerce.number().int().min(1).optional(),
})
const idParams = z.object({ id: z.string().min(1) })
const by = z.object({ by: z.string().trim().min(1).max(64) })

function slug(text: string): string {
  return text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'room'
}

export function roomRoutes(app: FastifyInstance, { config, store, engine }: Deps): void {
  const admin = { preHandler: requireKey(config.adminKey, 'x-admin-key') }

  const roomOf = (params: unknown): RoomRow => {
    const { id } = parse(idParams, params)
    const room = store.rooms.get(id)
    if (!room) throw new AppError(404, 'room_not_found', 'Room not found')
    return room
  }
  const snapshotOf = (room: RoomRow): RoomSnapshot => engine.snapshot(room, Date.now())

  app.get('/api/rooms', async () => {
    const now = Date.now()
    const roomRows = store.rooms.list()
    const rooms = roomRows.map((r) => engine.snapshot(r, now))
    const summary = { occupied: 0, vacant: 0, unconfirmed: 0, activeAlerts: store.alerts.countActiveAll(), devicesOffline: 0 }
    for (const r of rooms) {
      if (r.state === 'occupied' || r.state === 'likely_occupied') summary.occupied++
      else if (r.state === 'vacant') summary.vacant++
      else summary.unconfirmed++
    }
    const thresholds = new Map(roomRows.map((r) => [r.id, r.thresholds]))
    for (const d of store.devices.list()) {
      const t = (d.roomId && thresholds.get(d.roomId)) || DEFAULT_THRESHOLDS
      if (deviceStatusOf(d.lastSeen, null, now, t) === 'offline') summary.devicesOffline++
    }
    return { serverTime: new Date(now).toISOString(), summary, rooms }
  })

  app.post('/api/rooms', admin, async (req, reply) => {
    const body = parse(createRoom, req.body)
    if (store.rooms.findByName(body.hostel, body.name)) throw new AppError(409, 'room_exists', 'A room with this name already exists')
    const base = slug(body.name)
    let id = base
    for (let n = 2; store.rooms.get(id); n++) id = `${base}-${n}`
    const now = Date.now()
    store.rooms.insert({ id, ...body }, now)
    engine.evaluateRoom(id, now)
    return reply.status(201).send(snapshotOf(roomOf({ id })))
  })

  app.get('/api/rooms/:id/live', async (req) => ({
    serverTime: new Date().toISOString(),
    room: snapshotOf(roomOf(req.params)),
  }))

  app.get('/api/rooms/:id/history', async (req) => {
    const room = roomOf(req.params)
    const q = parse(historyQuery, req.query)
    const { from, to } = timeRange(q, Date.now(), 60 * 60_000)
    return buildHistory(store, room, from, to, q.step ?? null)
  })

  app.get('/api/rooms/:id/daily', async (req) => {
    const room = roomOf(req.params)
    const { from, to } = timeRange(parse(rangeQuery, req.query), Date.now(), 7 * DAY_MS)
    return { days: buildDaily(store, room, from, to) }
  })

  app.get('/api/rooms/:id/heatmap', async (req) => {
    const room = roomOf(req.params)
    const { from, to } = timeRange(parse(rangeQuery, req.query), Date.now(), 28 * DAY_MS)
    return { cells: buildHeatmap(store, room, from, to) }
  })

  app.get('/api/rooms/:id/events', async (req) => {
    const room = roomOf(req.params)
    const q = parse(eventsQuery, req.query)
    const { from, to } = timeRange(q, Date.now(), 30 * DAY_MS)
    const events = store.events.query({ roomId: room.id, from, to, limit: q.limit, before: q.before ?? null, types: null })
    const last = events[events.length - 1]
    return { events, nextBefore: events.length === q.limit && last ? last.id : null }
  })

  app.put('/api/rooms/:id/thresholds', admin, async (req) => {
    const room = roomOf(req.params)
    const { capacity, ...patch } = parse(thresholdPatch, req.body)
    const next: Thresholds = { ...room.thresholds, ...patch }
    if (next.co2ElevatedPpm >= next.co2HighPpm) throw new AppError(400, 'validation_error', 'co2ElevatedPpm must be below co2HighPpm')
    if (next.staleAfterSec >= next.offlineAfterSec) throw new AppError(400, 'validation_error', 'staleAfterSec must be below offlineAfterSec')
    store.rooms.update(room.id, capacity ?? room.capacity, next)
    engine.evaluateRoom(room.id, Date.now())
    return snapshotOf(roomOf({ id: room.id }))
  })

  app.post('/api/rooms/:id/reset-count', admin, async (req) => {
    const room = roomOf(req.params)
    resetCount(store, engine, room.id, parse(by, req.body).by, Date.now())
    return snapshotOf(room)
  })
}
