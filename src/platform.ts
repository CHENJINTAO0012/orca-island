// Platform defaults for the Orca CLI, its data directory, and opening bot links.
// Kept pure so the Windows/Linux behaviour is testable on any machine.
import { homedir } from 'node:os'
import { posix, win32 } from 'node:path'

type Env = Record<string, string | undefined>
export type Command = { cmd: string; args: string[]; windowsVerbatimArguments?: boolean }

export const defaultCli = (platform: NodeJS.Platform = process.platform, env: Env = process.env): string => {
  if (platform === 'darwin') return '/Applications/Orca.app/Contents/Resources/bin/orca'
  if (platform === 'win32') {
    const local = env.LOCALAPPDATA || win32.join(env.USERPROFILE || homedir(), 'AppData', 'Local')
    return win32.join(local, 'Programs', 'Orca', 'resources', 'bin', 'orca.exe')
  }
  return 'orca-ide'
}

export const orcaUserData = (platform: NodeJS.Platform = process.platform, env: Env = process.env): string | undefined => {
  if (env.ORCA_USER_DATA_PATH) return env.ORCA_USER_DATA_PATH
  if (platform === 'darwin') return posix.join(env.HOME || homedir(), 'Library', 'Application Support', 'orca')
  if (platform === 'win32') {
    const roaming = env.APPDATA || (env.USERPROFILE ? win32.join(env.USERPROFILE, 'AppData', 'Roaming') : undefined)
    return roaming ? win32.join(roaming, 'orca') : undefined
  }
  const base = env.XDG_CONFIG_HOME || (env.HOME ? posix.join(env.HOME, '.config') : undefined)
  return base ? posix.join(base, 'orca') : undefined
}

// Windows launchers need PATH/SystemRoot/ComSpec and friends; everything else is stripped, and the
// worker's ORCA_* variables must not scope the CLI to some pane or host.
const WIN_ENV = new Set([
  'path', 'systemroot', 'systemdrive', 'windir', 'comspec', 'pathext', 'temp', 'tmp', 'userprofile', 'appdata',
  'localappdata', 'programdata', 'programfiles', 'programfiles(x86)', 'commonprogramfiles', 'commonprogramfiles(x86)',
  'username', 'userdomain', 'homedrive', 'homepath', 'number_of_processors', 'processor_architecture', 'os', 'lang',
  'lc_all', 'lc_ctype', 'utf8'
])

export const cliEnv = (platform: NodeJS.Platform = process.platform, userDataPath?: string, source: Env = process.env): Record<string, string> => {
  const env: Record<string, string> = {}
  if (platform === 'win32') {
    for (const [k, v] of Object.entries(source)) if (v !== undefined && WIN_ENV.has(k.toLowerCase())) env[k] = v
  } else {
    env.HOME = source.HOME ?? ''
    env.PATH = '/usr/bin:/bin'
  }
  if (userDataPath) env.ORCA_USER_DATA_PATH = userDataPath
  return env
}

export const openUrlCommand = (url: string, platform: NodeJS.Platform = process.platform, env: Env = process.env): Command => {
  if (platform === 'darwin') return { cmd: '/usr/bin/open', args: [url] }
  if (platform === 'win32') return { cmd: env.ComSpec || env.COMSPEC || 'cmd.exe', args: ['/d', '/s', '/c', 'start', '', url] }
  return { cmd: 'xdg-open', args: [url] }
}

// Node cannot exec a .cmd/.bat directly. Prefer native launchers (orca.exe); when a .cmd is
// configured, go through cmd.exe with quoted args and refuse values that cmd cannot quote safely.
export const cliCommand = (cli: string, args: string[], platform: NodeJS.Platform = process.platform, env: Env = process.env): Command => {
  if (platform !== 'win32' || !/\.(cmd|bat)$/i.test(cli)) return { cmd: cli, args }
  if ([cli, ...args].some((s) => /["%\r\n]/.test(s))) throw new Error('unsafe argument for .cmd launcher')
  const line = [cli, ...args].map((s) => `"${s}"`).join(' ')
  return { cmd: env.ComSpec || env.COMSPEC || 'cmd.exe', args: ['/d', '/s', '/v:off', '/c', `"${line}"`], windowsVerbatimArguments: true }
}
