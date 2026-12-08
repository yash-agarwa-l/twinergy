import { formatIst, MINUTE_MS } from '../time/ist.js'
import type { Scenario } from './scenarios.js'

const CO2_TAU_SEC = 15 * 60

const noise = (amp: number): number => (Math.random() * 2 - 1) * amp

export interface DemoAirPayload {
  device_id: string
  sensor: string
  co2_ppm: number
  temperature_c: number
  relative_humidity_pct: number
  timestamp: string
  uptime_ms: number
  rssi: number
  firmware: string
}

export interface DemoCounterPayload {
  device_id: string
  entries: number
  exits: number
  occupancy: number
  capacity: number
  sensor_ready: boolean
  baseline_ready: boolean
  uptime_ms: number
  restart_number: number
}

/** People, the counter's RAM and CO2 of one room, advanced in small steps of simulated time. */
export class RoomSim {
  actual: number
  co2: number
  private entries: number
  private exits: number
  private restartNumber = 4
  private counterBoot: number
  private readonly airBoot: number
  private readonly pending: { at: number; people: number; counted: boolean }[]
  private restartAt: number | null
  private lastStep: number

  constructor(
    readonly scenario: Scenario,
    private readonly demoStart: number,
    startAt: number,
  ) {
    this.actual = scenario.initialPeople
    this.co2 = scenario.baseCo2 + scenario.initialPeople * scenario.ppmPerPerson * 0.8
    this.entries = scenario.initialCounted + 20
    this.exits = 20
    this.counterBoot = demoStart - 3 * 3_600_000
    this.airBoot = demoStart - 5 * 3_600_000
    this.pending = scenario.scripted
      .map((s) => ({ at: demoStart + s.atMin * MINUTE_MS, people: s.people, counted: s.counted }))
      .sort((a, b) => a.at - b.at)
    this.restartAt = scenario.counterRestartAtMin === null ? null : demoStart + scenario.counterRestartAtMin * MINUTE_MS
    this.lastStep = startAt
  }

  private cross(dir: 1 | -1, counted: boolean): void {
    this.actual += dir
    if (!counted || !this.scenario.calibrated || !this.scenario.counterId) return
    if (dir > 0) this.entries++
    else this.exits++
  }

  step(now: number): void {
    const dtSec = (now - this.lastStep) / 1000
    this.lastStep = now
    const sc = this.scenario

    while (this.pending[0] && this.pending[0].at <= now) {
      const s = this.pending.shift()
      if (!s) break
      for (let i = 0; i < Math.abs(s.people); i++) this.cross(s.people > 0 ? 1 : -1, s.counted)
    }
    if (this.restartAt !== null && this.restartAt <= now) {
      this.entries = 0
      this.exits = 0
      this.restartNumber++
      this.counterBoot = this.restartAt
      this.restartAt = null
    }
    const tr = sc.traffic
    if (tr) {
      if (this.actual < tr.max && Math.random() < (tr.enterPerMin * dtSec) / 60) this.cross(1, true)
      if (this.actual > tr.min && Math.random() < (tr.leavePerMinEach * this.actual * dtSec) / 60) this.cross(-1, true)
    }
    const target = sc.baseCo2 + this.actual * sc.ppmPerPerson
    this.co2 += (target - this.co2) * (dtSec / CO2_TAU_SEC) + noise(0.8) * Math.sqrt(dtSec / 5)
  }

  airOnline(now: number): boolean {
    const off = this.scenario.airOfflineAtMin
    return this.scenario.airId !== null && (off === null || now < this.demoStart + off * MINUTE_MS)
  }

  airPayload(now: number): DemoAirPayload | null {
    if (!this.scenario.airId || !this.airOnline(now)) return null
    return {
      device_id: this.scenario.airId,
      sensor: 'SCD40',
      co2_ppm: Math.round(this.co2 + noise(6)),
      temperature_c: Math.round((24 + this.actual * 0.3 + noise(0.15)) * 10) / 10,
      relative_humidity_pct: Math.round((52 + this.actual * 0.8 + noise(0.5)) * 10) / 10,
      timestamp: formatIst(now).replace(/:(\d\d)$/, '$1'),
      uptime_ms: now - this.airBoot,
      rssi: -52 - Math.round(Math.random() * 6),
      firmware: 'air-1.2.0',
    }
  }

  counterPayload(now: number): DemoCounterPayload | null {
    if (!this.scenario.counterId) return null
    return {
      device_id: this.scenario.counterId,
      entries: this.entries,
      exits: this.exits,
      occupancy: Math.max(0, this.entries - this.exits),
      capacity: 100,
      sensor_ready: true,
      baseline_ready: this.scenario.calibrated,
      uptime_ms: now - this.counterBoot,
      restart_number: this.restartNumber,
    }
  }
}
