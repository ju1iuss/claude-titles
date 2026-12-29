import type { Register } from 'claude-code'

const HELP = `/titel Edit red, Ads yellow 48px
Colours: red, yellow, blue, green, pink, orange, teal, purple, white, black. Stronger: hotred, hotyellow … or #FF3B3B. A colour or a size alone works too. Remove it: /titel off
On the window: drag to move, click to edit.`

/** The Mac app draws the title, because no plugin can reach the title bar. */
export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'titel',
      description: 'Big title on top of this window',
      argumentHint: 'Edit red, Ads yellow 48px',
      immediate: true,
    })

    return next(e)
  })

  on('command.run', { command: 'titel' }, async ($, e) => {
    const args = e.args.trim()

    if (args === '') {
      return { text: HELP }
    }

    const { exitCode } = await $.process.run(['open', '-g', `claude-titel://set?args=${encodeURIComponent(args)}`])

    if (exitCode !== 0) {
      return { text: 'The app "Claude Titles" is missing. Start install.command from the claude-titles folder first.' }
    }

    return { text: ['off', 'aus'].includes(args.toLowerCase()) ? 'Title removed.' : `Title set: ${args}` }
  })
}
