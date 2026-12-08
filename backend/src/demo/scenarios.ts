export interface Scripted {
  /** minutes relative to the moment the demo starts */
  atMin: number
  /** positive people walk in, negative walk out */
  people: number
  counted: boolean
}

export interface Traffic {
  enterPerMin: number
  leavePerMinEach: number
  min: number
  max: number
}

export interface Scenario {
  name: string
  floor: number
  capacity: number
  airId: string | null
  counterId: string | null
  calibrated: boolean
  baseCo2: number
  ppmPerPerson: number
  initialPeople: number
  /** what the counter shows at the start; differs from the people in a drifted room */
  initialCounted: number
  traffic: Traffic | null
  scripted: Scripted[]
  airOfflineAtMin: number | null
  counterRestartAtMin: number | null
}

const cycle = (enterAt: number, leaveAt: number, every: number, times: number, people: number): Scripted[] =>
  Array.from({ length: times }, (_, k) => [
    { atMin: enterAt + k * every, people, counted: false },
    { atMin: leaveAt + k * every, people: -people, counted: false },
  ]).flat()

const base = {
  calibrated: true,
  ppmPerPerson: 150,
  initialPeople: 0,
  initialCounted: 0,
  traffic: null,
  scripted: [],
  airOfflineAtMin: null,
  counterRestartAtMin: null,
  capacity: 4,
}

export const SCENARIOS: Scenario[] = [
  {
    ...base,
    name: 'J301',
    floor: 3,
    airId: 'Twinergy_ESP32_01',
    counterId: 'Twinergy_Counter_01',
    baseCo2: 440,
    initialPeople: 3,
    initialCounted: 3,
    traffic: { enterPerMin: 0.12, leavePerMinEach: 0.04, min: 1, max: 5 },
    counterRestartAtMin: -35,
  },
  {
    ...base,
    name: 'J302',
    floor: 3,
    airId: 'Twinergy_ESP32_02',
    counterId: 'Twinergy_Counter_02',
    baseCo2: 430,
    traffic: { enterPerMin: 0.01, leavePerMinEach: 0.2, min: 0, max: 2 },
  },
  {
    ...base,
    name: 'J308',
    floor: 3,
    airId: 'Twinergy_ESP32_03',
    counterId: 'Twinergy_Counter_03',
    baseCo2: 450,
    ppmPerPerson: 170,
    scripted: cycle(-10, 30, 60, 24, 4),
  },
  {
    ...base,
    name: 'J309',
    floor: 3,
    airId: 'Twinergy_ESP32_04',
    counterId: 'Twinergy_Counter_04',
    calibrated: false,
    baseCo2: 445,
    initialPeople: 1,
    traffic: { enterPerMin: 0.05, leavePerMinEach: 0.1, min: 0, max: 3 },
  },
  {
    ...base,
    name: 'J401',
    floor: 4,
    airId: 'Twinergy_ESP32_05',
    counterId: 'Twinergy_Counter_05',
    baseCo2: 435,
    initialCounted: 2,
  },
  {
    ...base,
    name: 'J405',
    floor: 4,
    airId: 'Twinergy_ESP32_06',
    counterId: 'Twinergy_Counter_06',
    baseCo2: 450,
    initialPeople: 2,
    initialCounted: 2,
    traffic: { enterPerMin: 0.05, leavePerMinEach: 0.03, min: 1, max: 3 },
    airOfflineAtMin: -12,
  },
  {
    ...base,
    name: 'J408',
    floor: 4,
    airId: 'Twinergy_ESP32_07',
    counterId: 'Twinergy_Counter_07',
    baseCo2: 450,
    ppmPerPerson: 180,
    capacity: 8,
    scripted: [{ atMin: -70, people: 6, counted: true }],
    traffic: { enterPerMin: 0.03, leavePerMinEach: 0.01, min: 5, max: 7 },
  },
  {
    ...base,
    name: 'J412',
    floor: 4,
    airId: 'Twinergy_ESP32_08',
    counterId: null,
    baseCo2: 440,
    initialPeople: 1,
    traffic: { enterPerMin: 0.06, leavePerMinEach: 0.08, min: 0, max: 3 },
  },
]

export const NEW_DEVICE_ID = 'Twinergy_ESP32_09'
export const HOSTEL = 'Block J'
