import { createHash, timingSafeEqual } from 'node:crypto'
import type { FastifyRequest } from 'fastify'
import { z } from 'zod'
import { AppError } from '../errors.js'
import { parseInstant } from '../time/ist.js'

export function parse<S extends z.ZodType>(schema: S, data: unknown): z.infer<S> {
  const result = schema.safeParse(data)
  if (result.success) return result.data
  const first = result.error.issues[0]
  const where = first && first.path.length > 0 ? `${first.path.join('.')}: ` : ''
  throw new AppError(400, 'validation_error', `${where}${first?.message ?? 'Invalid request'}`)
}

const digest = (s: string) => createHash('sha256').update(s).digest()

export function keyMatches(expected: string, given: string | string[] | undefined): boolean {
  if (typeof given !== 'string') return false
  return timingSafeEqual(digest(expected), digest(given))
}

export function requireKey(expected: string | null, header: string) {
  return async (req: FastifyRequest): Promise<void> => {
    if (expected !== null && !keyMatches(expected, req.headers[header])) {
      throw new AppError(401, 'unauthorized', `Missing or wrong ${header}`)
    }
  }
}

export function instantParam(name: string, value: string | undefined, fallback: number): number {
  if (value === undefined || value === '') return fallback
  const t = parseInstant(value)
  if (t === null) throw new AppError(400, 'validation_error', `${name} must be an ISO 8601 time or a YYYY-MM-DD date`)
  return t
}

export function timeRange(query: { from?: string; to?: string }, now: number, defaultSpanMs: number): { from: number; to: number } {
  const to = instantParam('to', query.to, now)
  const from = instantParam('from', query.from, to - defaultSpanMs)
  if (from >= to) throw new AppError(400, 'validation_error', 'from must be earlier than to')
  return { from, to }
}
