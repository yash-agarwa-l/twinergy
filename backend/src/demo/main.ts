import { existsSync, rmSync } from 'node:fs'
import { resolve } from 'node:path'
import { buildApp } from '../app.js'
import { loadConfig } from '../config.js'
import { startTicker } from '../engine/ticker.js'
import { seedDemo } from './seed.js'
import { startSimulator } from './simulator.js'

const configured = loadConfig()
const DEMO_DB = process.env.DEMO_DB_PATH || 'data/demo.db'

const protectedPaths = [configured.dbPath, 'data/twinergy.db'].map((p) => resolve(p))
if (protectedPaths.includes(resolve(DEMO_DB))) {
  throw new Error(`Refusing to recreate ${DEMO_DB}: it is the real database path. Set DEMO_DB_PATH to another file.`)
}
for (const suffix of ['', '-wal', '-shm']) if (existsSync(DEMO_DB + suffix)) rmSync(DEMO_DB + suffix)

const config = { ...configured, dbPath: DEMO_DB, counterPoll: [] }
const app = await buildApp(config)
const log = app.server.log

const seeded = seedDemo(app, Date.now())
log.info('demo data seeded')

const stopTicker = startTicker(app.store, app.engine, log)
await app.server.listen({ port: config.port, host: config.host })
const baseUrl = `http://127.0.0.1:${(app.server.server.address() as { port: number }).port}`
let lastError = 0
const stopSim = startSimulator({ baseUrl, deviceKey: config.deviceApiKey }, seeded.sims, seeded.fresh, (err) => {
  if (Date.now() - lastError > 10_000) {
    lastError = Date.now()
    log.error({ err: String(err) }, 'simulator request failed')
  }
})

let closing = false
async function shutdown(): Promise<void> {
  if (closing) return
  closing = true
  stopSim()
  stopTicker()
  await app.server.close()
  app.store.close()
  process.exit(0)
}
process.on('SIGINT', shutdown)
process.on('SIGTERM', shutdown)
