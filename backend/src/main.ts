import { buildApp } from './app.js'
import { loadConfig } from './config.js'
import { startPoller } from './ingest/poller.js'
import { startTicker } from './engine/ticker.js'

try {
  process.loadEnvFile()
} catch {
  // no .env file
}

const config = loadConfig()
const app = await buildApp(config)
const log = app.server.log

const stopTicker = startTicker(app.store, app.engine, log)
const stopPoller = startPoller(config.counterPoll, app.store, app.engine, log)

let closing = false
async function shutdown(): Promise<void> {
  if (closing) return
  closing = true
  stopTicker()
  stopPoller()
  await app.server.close()
  app.store.close()
  process.exit(0)
}
process.on('SIGINT', shutdown)
process.on('SIGTERM', shutdown)

await app.server.listen({ port: config.port, host: config.host })
