import { z } from 'zod'

const deviceId = z.string().regex(/^[A-Za-z0-9_.:-]{1,64}$/, 'device_id must be 1-64 letters, digits or _ . : -')
const uptime = z.number().int().min(0)
const extras = { rssi: z.number().optional(), firmware: z.string().max(64).optional() }

export const airPayload = z.object({
  device_id: deviceId,
  sensor: z.string().max(32).optional(),
  co2_ppm: z.number(),
  temperature_c: z.number(),
  relative_humidity_pct: z.number(),
  timestamp: z.string().max(64).optional(),
  uptime_ms: uptime.optional(),
  ...extras,
})

export const counterPayload = z.object({
  device_id: deviceId,
  entries: z.number().int().min(0),
  exits: z.number().int().min(0),
  occupancy: z.number().optional(),
  capacity: z.number().optional(),
  sensor_ready: z.boolean(),
  baseline_ready: z.boolean(),
  uptime_ms: uptime,
  restart_number: z.number().int().min(0).optional(),
  ...extras,
})

/** What the counter's own GET /data returns; there is no identity or uptime. */
export const polledCounter = z.object({
  entries: z.number().int().min(0),
  exits: z.number().int().min(0),
  sensor_ready: z.boolean(),
  baseline_ready: z.boolean(),
})

export type AirPayload = z.infer<typeof airPayload>
export type CounterPayload = z.infer<typeof counterPayload>
