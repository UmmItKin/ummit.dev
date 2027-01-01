import { parse } from 'yaml'
// Import the raw text so Vite tracks the file: editing config.yaml hot-reloads
// the dev server, and the content is bundled so no runtime fs read is needed.
import rawConfig from '../../config.yaml?raw'

interface AppConfig {
  staleNotice?: { enabled?: boolean, preview?: boolean, days?: number, title?: string, message?: string, button?: string }
}

const raw = (parse(rawConfig) ?? {}) as AppConfig

export const staleNotice = {
  enabled: Boolean(raw.staleNotice?.enabled),
  preview: Boolean(raw.staleNotice?.preview),
  days: Number(raw.staleNotice?.days) || 30,
  title: raw.staleNotice?.title || 'Site not updated',
  message: raw.staleNotice?.message || 'This website has not been updated for many days.',
  button: raw.staleNotice?.button || 'Got it',
}
