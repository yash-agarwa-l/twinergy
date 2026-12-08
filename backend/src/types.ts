export type RoomState = 'occupied' | 'likely_occupied' | 'vacant' | 'likely_vacant' | 'unknown'
export type Freshness = 'live' | 'stale' | 'offline'
export type Co2Band = 'good' | 'elevated' | 'high'
export type Trend = 'rising' | 'steady' | 'falling'
export type DeviceType = 'air' | 'counter'
export type DeviceStatus = 'online' | 'stale' | 'offline' | 'faulty'
export type AlertType =
  | 'co2_high'
  | 'device_offline'
  | 'counter_uncalibrated'
  | 'count_drift'
  | 'over_capacity'
  | 'sensor_fault'
  | 'duplicate_device'
export type EventType =
  | 'entry'
  | 'exit'
  | 'counter_restart'
  | 'calibrated'
  | 'count_reset'
  | 'device_offline'
  | 'device_online'
  | 'alert_raised'

export interface Thresholds {
  co2ElevatedPpm: number
  co2HighPpm: number
  staleAfterSec: number
  offlineAfterSec: number
  vacancyTimeoutMin: number
  co2RisePpmPer5Min: number
  driftMarginPpm: number
  driftWindowMin: number
}

export interface Device {
  deviceId: string
  type: DeviceType
  roomId: string | null
  roomName: string | null
  status: DeviceStatus
  lastSeen: string | null
  uptimeMs: number | null
  restarts24h: number
  timeSynced: boolean | null
  sensorReady: boolean | null
  baselineReady: boolean | null
  calibrationSuspect: boolean
  firmware: string | null
  rssi: number | null
  restartDetection: 'reliable' | 'weak' | null
}

export interface DeviceDetail extends Device {
  lastPayload: object | null
}

export interface OccupancyPanel {
  count: number
  rawCount: number
  entriesToday: number
  exitsToday: number
  drifted: boolean
  freshness: Freshness
  updatedAt: string
}

export interface AirPanel {
  co2Ppm: number
  temperatureC: number
  humidityPct: number
  co2Band: Co2Band
  co2Trend: Trend
  co2Slope: number
  emptyLevelPpm: number | null
  highSince: string | null
  outOfRange: boolean
  freshness: Freshness
  updatedAt: string
}

export interface RoomSnapshot {
  id: string
  hostel: string
  floor: number
  name: string
  capacity: number
  state: RoomState
  stateSince: string
  stateReason: string
  occupancy: OccupancyPanel | null
  air: AirPanel | null
  activeAlerts: number
  devices: Device[]
  thresholds: Thresholds
}

export interface RoomEvent {
  id: number
  roomId: string
  at: string
  type: EventType
  detail: string
}

export interface Alert {
  id: number
  roomId: string | null
  roomName: string | null
  deviceId: string | null
  type: AlertType
  message: string
  startedAt: string
  endedAt: string | null
  acknowledgedBy: string | null
  acknowledgedAt: string | null
}

export const DEFAULT_THRESHOLDS: Thresholds = {
  co2ElevatedPpm: 800,
  co2HighPpm: 1200,
  staleAfterSec: 15,
  offlineAfterSec: 60,
  vacancyTimeoutMin: 10,
  co2RisePpmPer5Min: 30,
  driftMarginPpm: 100,
  driftWindowMin: 30,
}
