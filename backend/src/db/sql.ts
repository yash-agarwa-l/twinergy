import type { DatabaseSync, SQLInputValue } from 'node:sqlite'

export type Param = null | number | string
export type Params = Param[] | Record<string, Param>

export interface Stmt<R> {
  get(params?: Params): R | undefined
  all(params?: Params): R[]
  run(params?: Params): { changes: number; lastInsertRowid: number }
}

type Bind = (SQLInputValue | Record<string, SQLInputValue>)[]

function bind(params: Params | undefined): Bind {
  if (!params) return []
  return Array.isArray(params) ? params : [params]
}

export function stmt<R = never>(db: DatabaseSync, sql: string): Stmt<R> {
  const s = db.prepare(sql)
  return {
    get: (p) => s.get(...(bind(p) as [])) as unknown as R | undefined,
    all: (p) => s.all(...(bind(p) as [])) as unknown as R[],
    run: (p) => {
      const r = s.run(...(bind(p) as []))
      return { changes: Number(r.changes), lastInsertRowid: Number(r.lastInsertRowid) }
    },
  }
}

export const flag = (v: boolean | null | undefined): number | null => (v === null || v === undefined ? null : v ? 1 : 0)
