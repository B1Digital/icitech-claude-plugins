import type { Register } from 'claude-code'
import { yakala, yonlendir } from './yonlendir'

export const register: Register = (on) => {
  on('http.fetch', yonlendir).catch(yakala)
}
