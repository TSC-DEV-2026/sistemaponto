/** Aceita só http(s) absoluto ou path relativo do próprio site. Bloqueia javascript: e data:. */
export function safeHref(raw: string | null | undefined): string | null {
  if (raw == null) {
    return null
  }
  const value = raw.trim()
  if (!value) {
    return null
  }
  if (value.startsWith("/") && !value.startsWith("//")) {
    return value
  }
  try {
    const url = new URL(value)
    if (url.protocol === "http:" || url.protocol === "https:") {
      return url.toString()
    }
  } catch {
    return null
  }
  return null
}
