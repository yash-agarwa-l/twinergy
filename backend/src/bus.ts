import type { RoomEvent } from './types.js'

export interface BusEvents {
  /** air readings are pushed at once, everything else may be rate limited */
  room: { roomId: string; trigger: 'air' | 'other' }
  event: RoomEvent
  alerts: null
}

type Listener<T> = (payload: T) => void

export class Bus {
  private listeners: { [K in keyof BusEvents]: Set<Listener<BusEvents[K]>> } = {
    room: new Set(),
    event: new Set(),
    alerts: new Set(),
  }

  on<K extends keyof BusEvents>(name: K, fn: Listener<BusEvents[K]>): () => void {
    this.listeners[name].add(fn)
    return () => void this.listeners[name].delete(fn)
  }

  emit<K extends keyof BusEvents>(name: K, payload: BusEvents[K]): void {
    for (const fn of this.listeners[name]) fn(payload)
  }
}
