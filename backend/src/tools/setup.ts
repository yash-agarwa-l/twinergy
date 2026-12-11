/**
 * Recreates rooms and device assignments on a server, for example after a redeploy that
 * started with an empty database. Safe to run again: existing rooms and assignments are kept.
 *
 *   TWINERGY_URL=http://host:3000 ADMIN_KEY=... npm run setup -- setup.json
 */
import { readFileSync } from 'node:fs'
import { z } from 'zod'

const layout = z.object({
  rooms: z.array(
    z.object({
      hostel: z.string().min(1),
      floor: z.number().int(),
      name: z.string().min(1),
      capacity: z.number().int().min(1),
      devices: z.array(z.string().min(1)).default([]),
    }),
  ),
})

interface ApiRoom {
  id: string
  hostel: string
  name: string
}
interface ApiDevice {
  deviceId: string
  roomId: string | null
}

const WAIT_MS = Number(process.env.WAIT_SECONDS ?? 300) * 1000
const POLL_MS = 5000

const base = (process.env.TWINERGY_URL ?? 'http://localhost:3000').replace(/\/+$/, '')
const adminKey = process.env.ADMIN_KEY ?? ''
const file = process.argv[2]
if (!file) {
  console.error('Usage: TWINERGY_URL=... ADMIN_KEY=... npm run setup -- <layout.json>')
  process.exit(2)
}
const plan = layout.parse(JSON.parse(readFileSync(file, 'utf8')))

async function call<T>(method: string, path: string, body?: object): Promise<{ status: number; data: T }> {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(adminKey ? { 'x-admin-key': adminKey } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  })
  const data = (await res.json()) as T
  if (res.status === 401) throw new Error('The server refused the admin key (set ADMIN_KEY)')
  return { status: res.status, data }
}

const message = (data: unknown): string =>
  (data as { error?: { message?: string } }).error?.message ?? JSON.stringify(data)

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms))

async function run(): Promise<boolean> {
  const { data: existing } = await call<{ rooms: ApiRoom[] }>('GET', '/api/rooms')
  const roomIds = new Map<string, string>()
  for (const room of plan.rooms) {
    const key = `${room.hostel}|${room.name}`
    const found = existing.rooms.find((r) => `${r.hostel}|${r.name}` === key)
    if (found) {
      roomIds.set(key, found.id)
      console.log(`room ${room.name}: already there`)
      continue
    }
    const { status, data } = await call<ApiRoom>('POST', '/api/rooms', {
      hostel: room.hostel,
      floor: room.floor,
      name: room.name,
      capacity: room.capacity,
    })
    if (status !== 201) throw new Error(`room ${room.name}: ${message(data)}`)
    roomIds.set(key, data.id)
    console.log(`room ${room.name}: created`)
  }

  // A board exists on the server only after it has sent once, so wait for the missing ones.
  let pending = plan.rooms.flatMap((room) =>
    room.devices.map((deviceId) => ({ deviceId, room: room.name, roomId: roomIds.get(`${room.hostel}|${room.name}`)! })),
  )
  const deadline = Date.now() + WAIT_MS
  let failed = false
  while (pending.length > 0) {
    const { data } = await call<{ devices: ApiDevice[] }>('GET', '/api/devices')
    const known = new Map(data.devices.map((d) => [d.deviceId, d]))
    const waiting: typeof pending = []
    for (const item of pending) {
      const device = known.get(item.deviceId)
      if (!device) {
        waiting.push(item)
        continue
      }
      if (device.roomId === item.roomId) {
        console.log(`${item.deviceId}: already in ${item.room}`)
        continue
      }
      const { status, data: result } = await call('PUT', `/api/devices/${encodeURIComponent(item.deviceId)}`, {
        roomId: item.roomId,
      })
      if (status === 200) console.log(`${item.deviceId}: assigned to ${item.room}`)
      else {
        failed = true
        console.error(`${item.deviceId}: ${message(result)}`)
      }
    }
    pending = waiting
    if (pending.length === 0) break
    if (Date.now() >= deadline) {
      failed = true
      console.error(`Never heard from: ${pending.map((p) => p.deviceId).join(', ')}. Power them on and run this again.`)
      break
    }
    console.log(`waiting for ${pending.map((p) => p.deviceId).join(', ')} to send data...`)
    await sleep(POLL_MS)
  }
  return failed
}

try {
  process.exit((await run()) ? 1 : 0)
} catch (err) {
  const cause = err instanceof TypeError ? `cannot reach ${base}` : (err as Error).message
  console.error(`Setup failed: ${cause}`)
  process.exit(1)
}
