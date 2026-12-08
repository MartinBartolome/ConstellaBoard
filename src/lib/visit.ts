import { SUPABASE_ANON_KEY, SUPABASE_URL, isBackendConfigured } from '../sync/config'

export type VisitPage = 'start' | 'brett' | 'sitzung' | 'datenschutz'

const counted = new Set<VisitPage>()

/** Ordnet einen Pfad einem festen Seitennamen zu (keine IDs, keine Token). */
export function visitPageFor(path: string): VisitPage | null {
  if (path === '/') return 'start'
  if (path === '/brett') return 'brett'
  if (path === '/datenschutz') return 'datenschutz'
  if (/^\/s\/[A-Za-z0-9_-]{8,64}\/?$/.test(path)) return 'sitzung'
  return null
}

/**
 * Zählt einen Seitenaufruf in der anonymen Tagesstatistik.
 * Übertragen wird nur der Seitenname – keine Kennung, kein Cookie.
 * Pro Seitenladen wird jede Seite höchstens einmal gezählt.
 */
export function recordVisit(path: string, opts: { enabled?: boolean } = {}): void {
  const enabled = opts.enabled ?? (import.meta.env.PROD && isBackendConfigured() && !navigator.webdriver)
  const page = visitPageFor(path)
  if (!enabled || !page || counted.has(page)) return
  counted.add(page)
  void fetch(`${SUPABASE_URL}/rest/v1/rpc/record_visit`, {
    method: 'POST',
    headers: { apikey: SUPABASE_ANON_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_page: page }),
    keepalive: true,
    credentials: 'omit',
    referrerPolicy: 'no-referrer',
  }).catch(() => undefined)
}
