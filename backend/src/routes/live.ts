import type { FastifyInstance } from 'fastify'
import type { WebSocket } from 'ws'
import { z } from 'zod'
import type { Deps } from '../deps.js'
import type { RoomSnapshot } from '../types.js'

const PING_MS = 10_000
const UNCHANGED_EVERY_MS = 4_500

const subscribe = z.object({
  type: z.literal('subscribe'),
  rooms: z.union([z.literal('all'), z.array(z.string())]),
})

interface Client {
  socket: WebSocket
  rooms: 'all' | Set<string>
  sent: Map<string, { at: number; signature: string }>
}

const OPEN = 1

function signature(r: RoomSnapshot): string {
  return JSON.stringify([
    r.state,
    r.occupancy?.rawCount,
    r.occupancy?.drifted,
    r.occupancy?.freshness,
    r.air?.freshness,
    r.activeAlerts,
    r.devices.map((d) => d.status),
  ])
}

function send(client: Client, message: object): void {
  if (client.socket.readyState === OPEN) client.socket.send(JSON.stringify(message))
}

export function liveRoutes(app: FastifyInstance, { store, engine, bus }: Deps): void {
  const clients = new Set<Client>()
  const wants = (c: Client, roomId: string) => c.rooms === 'all' || c.rooms.has(roomId)

  function pushRoom(c: Client, snapshot: RoomSnapshot, now: number, force: boolean): void {
    const sig = signature(snapshot)
    const last = c.sent.get(snapshot.id)
    if (!force && last && last.signature === sig && now - last.at < UNCHANGED_EVERY_MS) return
    c.sent.set(snapshot.id, { at: now, signature: sig })
    send(c, { type: 'room', serverTime: new Date(now).toISOString(), room: snapshot })
  }

  const offRoom = bus.on('room', ({ roomId, trigger }) => {
    const interested = [...clients].filter((c) => wants(c, roomId))
    if (interested.length === 0) return
    const now = Date.now()
    const snapshot = engine.snapshotById(roomId, now)
    if (!snapshot) return
    for (const c of interested) pushRoom(c, snapshot, now, trigger === 'air')
  })
  const offEvent = bus.on('event', (event) => {
    for (const c of clients) if (wants(c, event.roomId)) send(c, { type: 'event', event })
  })
  const offAlerts = bus.on('alerts', () => {
    for (const c of clients) send(c, { type: 'alerts' })
  })
  const ping = setInterval(() => {
    for (const c of clients) send(c, { type: 'ping' })
  }, PING_MS)
  app.addHook('onClose', async () => {
    clearInterval(ping)
    offRoom()
    offEvent()
    offAlerts()
    for (const c of clients) c.socket.close()
  })

  app.get('/api/live', { websocket: true }, (socket) => {
    const client: Client = { socket, rooms: new Set(), sent: new Map() }
    clients.add(client)
    socket.on('close', () => clients.delete(client))
    socket.on('error', () => clients.delete(client))
    socket.on('message', (data) => {
      let json: unknown
      try {
        json = JSON.parse(data.toString())
      } catch {
        return
      }
      const msg = subscribe.safeParse(json)
      if (!msg.success) return
      client.rooms = msg.data.rooms === 'all' ? 'all' : new Set(msg.data.rooms)
      client.sent.clear()
      const now = Date.now()
      for (const room of store.rooms.list()) {
        if (wants(client, room.id)) pushRoom(client, engine.snapshot(room, now), now, true)
      }
    })
  })
}
