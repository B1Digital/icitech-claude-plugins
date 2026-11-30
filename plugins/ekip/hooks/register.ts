import type { Register } from 'claude-code'
import { yonlendir } from './yonlendir'

export const register: Register = (on) => {
  on('http.fetch', yonlendir)
}
