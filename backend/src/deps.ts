import type { Bus } from './bus.js'
import type { Config } from './config.js'
import type { Store } from './db/store.js'
import type { Engine } from './engine/engine.js'

export interface Deps {
  config: Config
  store: Store
  engine: Engine
  bus: Bus
}
