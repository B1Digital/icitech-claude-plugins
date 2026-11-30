export type Seviye = 'ekip-ust' | 'ekip-orta' | 'ekip-metin' | 'ekip-ceviri' | 'ekip-hafif' | 'ekip-yerel'

/** The last routing decision, for panels (ajanlar) to show the real model. */
export type Son = {
  seviye: Seviye
  /** The model the request went to; for claude-yedek, the Claude model it kept. */
  model: string
  yol: 'proxy' | 'yerel' | 'claude-yedek' | 'red'
  /** ms since epoch, when the decision was made. */
  zaman: number
}

declare module 'claude-code' {
  interface PluginState {
    'ekip': { son: Son }
  }
}
