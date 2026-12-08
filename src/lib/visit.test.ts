import { describe, expect, it, vi } from 'vitest'
import { recordVisit, visitPageFor } from './visit'

describe('visitPageFor', () => {
  it('ordnet Pfade festen Seitennamen zu', () => {
    expect(visitPageFor('/')).toBe('start')
    expect(visitPageFor('/brett')).toBe('brett')
    expect(visitPageFor('/datenschutz')).toBe('datenschutz')
    expect(visitPageFor('/s/abcdEFGH1234_-xy')).toBe('sitzung')
    expect(visitPageFor('/irgendwas')).toBeNull()
  })
})

describe('recordVisit', () => {
  it('sendet nur den Seitennamen und zählt jede Seite einmal', () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(null, { status: 204 }))
    vi.stubGlobal('fetch', fetchMock)
    recordVisit('/s/abcdEFGH1234_-xy', { enabled: true })
    recordVisit('/s/zzzzzzzzzzzzzzzz', { enabled: true })
    expect(fetchMock).toHaveBeenCalledTimes(1)
    const [url, init] = fetchMock.mock.calls[0]!
    expect(String(url)).toMatch(/\/rest\/v1\/rpc\/record_visit$/)
    expect(JSON.parse(init.body)).toEqual({ p_page: 'sitzung' })
    expect(init.credentials).toBe('omit')
    vi.unstubAllGlobals()
  })

  it('macht nichts, wenn abgeschaltet', () => {
    const fetchMock = vi.fn()
    vi.stubGlobal('fetch', fetchMock)
    recordVisit('/', { enabled: false })
    expect(fetchMock).not.toHaveBeenCalled()
    vi.unstubAllGlobals()
  })
})
