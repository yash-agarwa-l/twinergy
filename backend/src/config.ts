export interface CounterPollTarget {
  deviceId: string
  url: string
}

export interface Config {
  port: number
  host: string
  dbPath: string
  adminKey: string | null
  deviceApiKey: string | null
  counterPoll: CounterPollTarget[]
  /** Folder with the built web app; served at / when it exists. */
  webDir: string
}

function parsePoll(raw: string): CounterPollTarget[] {
  const targets: CounterPollTarget[] = []
  for (const part of raw.split(',')) {
    const item = part.trim()
    if (!item) continue
    const at = item.indexOf('@')
    if (at <= 0) throw new Error(`COUNTER_POLL entry "${item}" must look like device_id@http://host`)
    targets.push({ deviceId: item.slice(0, at), url: item.slice(at + 1).replace(/\/+$/, '') })
  }
  return targets
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const port = Number(env.PORT ?? 3000)
  if (!Number.isInteger(port) || port < 0 || port > 65535) throw new Error('PORT must be a valid port number')
  return {
    port,
    host: env.HOST || '0.0.0.0',
    dbPath: env.DB_PATH || 'data/twinergy.db',
    adminKey: env.ADMIN_KEY || null,
    deviceApiKey: env.DEVICE_API_KEY || null,
    counterPoll: parsePoll(env.COUNTER_POLL ?? ''),
    webDir: env.WEB_DIR || 'public',
  }
}
