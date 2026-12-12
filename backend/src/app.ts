import cors from '@fastify/cors'
import fastifyStatic from '@fastify/static'
import websocket from '@fastify/websocket'
import Fastify, { type FastifyError, type FastifyInstance } from 'fastify'
import { existsSync } from 'node:fs'
import { resolve } from 'node:path'
import { Bus } from './bus.js'
import type { Config } from './config.js'
import type { Deps } from './deps.js'
import { createStore } from './db/store.js'
import { createEngine } from './engine/engine.js'
import { AppError } from './errors.js'
import { alertRoutes } from './routes/alerts.js'
import { deviceRoutes } from './routes/device.js'
import { deviceListRoutes } from './routes/devices.js'
import { exportRoutes } from './routes/export.js'
import { liveRoutes } from './routes/live.js'
import { roomRoutes } from './routes/rooms.js'

export interface App extends Deps {
  server: FastifyInstance
}

function errorBody(code: string, message: string) {
  return { error: { code, message } }
}

export async function buildApp(config: Config): Promise<App> {
  const store = createStore(config.dbPath)
  const bus = new Bus()
  const engine = createEngine(store, bus)
  const deps: Deps = { config, store, engine, bus }

  const server = Fastify({ logger: { level: 'info' }, disableRequestLogging: true })
  await server.register(cors, {
    origin: '*',
    methods: ['GET', 'POST', 'PUT', 'OPTIONS'],
    allowedHeaders: ['content-type', 'x-admin-key', 'x-device-key'],
  })
  await server.register(websocket, { options: { perMessageDeflate: true } })

  server.setErrorHandler((err: FastifyError, req, reply) => {
    if (err instanceof AppError) return reply.status(err.status).send(errorBody(err.code, err.message))
    const status = err.statusCode ?? 500
    if (status >= 400 && status < 500) {
      return reply.status(status).send(errorBody(status === 404 ? 'not_found' : 'bad_request', err.message))
    }
    req.log.error(err)
    return reply.status(500).send(errorBody('internal_error', 'Unexpected error'))
  })
  // The web app, when built into webDir, is served from the same address as the API,
  // so the browser needs no CORS and no second host.
  const webDir = resolve(config.webDir)
  const hasWeb = existsSync(resolve(webDir, 'index.html'))
  if (hasWeb) {
    await server.register(fastifyStatic, {
      root: webDir,
      wildcard: false,
      cacheControl: false,
      setHeaders: (res, path) => {
        // index.html and the bootstrap scripts must update on each deploy; hashed assets can be cached.
        const always = /(index\.html|flutter_bootstrap\.js|flutter_service_worker\.js|version\.json|main\.dart\.js)$/
        res.setHeader('Cache-Control', always.test(path) ? 'no-cache' : 'public, max-age=3600')
      },
    })
  }
  server.setNotFoundHandler((req, reply) => {
    if (hasWeb && req.method === 'GET' && !req.url.startsWith('/api/')) return reply.sendFile('index.html')
    return reply.status(404).send(errorBody('not_found', 'Route not found'))
  })

  server.get('/api/health', async () => ({ ok: true, serverTime: new Date().toISOString() }))
  deviceRoutes(server, deps)
  roomRoutes(server, deps)
  deviceListRoutes(server, deps)
  alertRoutes(server, deps)
  exportRoutes(server, deps)
  liveRoutes(server, deps)

  return { server, ...deps }
}
