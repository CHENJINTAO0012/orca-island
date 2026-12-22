// Per-display settings, stored as JSON in the `screens` setting and sent as an object to the helper.
export type ScreenStyle = 'inherit' | 'top' | 'sidebar' | 'right'
export type ScreenPref = { visible: boolean; style: ScreenStyle }
export type ScreenMap = Record<string, ScreenPref>

const KEYS = /^[A-Za-z0-9:_-]{1,128}$/
const STYLES: ScreenStyle[] = ['inherit', 'top', 'sidebar', 'right']

/** Parses stored JSON or a helper map; undefined when the input is not a map at all. */
export function normalizeScreens(input: unknown): ScreenMap | undefined {
  let raw = input
  if (typeof raw === 'string') {
    try {
      raw = JSON.parse(raw)
    } catch {
      return {}
    }
  }
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return undefined
  const out: ScreenMap = {}
  for (const [key, v] of Object.entries(raw as Record<string, unknown>)) {
    if (!KEYS.test(key) || !v || typeof v !== 'object' || Array.isArray(v)) continue
    const p = v as Record<string, unknown>
    out[key] = {
      visible: p.visible !== false,
      style: STYLES.includes(p.style as ScreenStyle) ? (p.style as ScreenStyle) : 'inherit'
    }
  }
  return out
}

export const parseScreens = (input: unknown): ScreenMap => normalizeScreens(input) ?? {}
