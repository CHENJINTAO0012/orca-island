import { assert, test } from 'orca/testing'
import { cliCommand, cliEnv, defaultCli, openUrlCommand, orcaUserData } from './platform'

test('defaultCli picks each platform launcher', () => {
  assert.equal(defaultCli('darwin', {}), '/Applications/Orca.app/Contents/Resources/bin/orca')
  assert.equal(defaultCli('win32', { LOCALAPPDATA: 'C:\\Users\\me\\AppData\\Local' }), 'C:\\Users\\me\\AppData\\Local\\Programs\\Orca\\resources\\bin\\orca.exe')
  assert.equal(defaultCli('win32', { USERPROFILE: 'C:\\Users\\me' }), 'C:\\Users\\me\\AppData\\Local\\Programs\\Orca\\resources\\bin\\orca.exe')
  assert.equal(defaultCli('linux', {}), 'orca-ide')
})

test('orcaUserData resolves platform data dirs and honours ORCA_USER_DATA_PATH', () => {
  assert.equal(orcaUserData('darwin', { HOME: '/Users/me' }), '/Users/me/Library/Application Support/orca')
  assert.equal(orcaUserData('win32', { APPDATA: 'C:\\Users\\me\\AppData\\Roaming' }), 'C:\\Users\\me\\AppData\\Roaming\\orca')
  assert.equal(orcaUserData('win32', { USERPROFILE: 'C:\\Users\\me' }), 'C:\\Users\\me\\AppData\\Roaming\\orca')
  assert.equal(orcaUserData('linux', { XDG_CONFIG_HOME: '/home/me/.cfg' }), '/home/me/.cfg/orca')
  assert.equal(orcaUserData('linux', { HOME: '/home/me' }), '/home/me/.config/orca')
  assert.equal(orcaUserData('win32', { ORCA_USER_DATA_PATH: 'D:\\custom', APPDATA: 'C:\\Users\\me\\AppData\\Roaming' }), 'D:\\custom')
})

test('cliEnv keeps what a Windows launcher needs and drops worker ORCA_* variables', () => {
  const env = cliEnv('win32', 'C:\\Users\\me\\AppData\\Roaming\\orca', {
    Path: 'C:\\Windows\\System32;C:\\Program Files\\Orca\\bin', SystemRoot: 'C:\\Windows', ComSpec: 'C:\\Windows\\System32\\cmd.exe',
    APPDATA: 'C:\\Users\\me\\AppData\\Roaming', ORCA_USER_DATA_PATH: 'old', ORCA_PANE: 'pane', ELECTRON_RUN_AS_NODE: '1', NODE_ENV: 'x'
  })
  assert.equal(env.Path, 'C:\\Windows\\System32;C:\\Program Files\\Orca\\bin')
  assert.equal(env.SystemRoot, 'C:\\Windows')
  assert.equal(env.ComSpec, 'C:\\Windows\\System32\\cmd.exe')
  assert.equal(env.ORCA_USER_DATA_PATH, 'C:\\Users\\me\\AppData\\Roaming\\orca')
  assert.equal(env.ORCA_PANE, undefined)
  assert.equal(env.ELECTRON_RUN_AS_NODE, undefined)
  assert.equal(env.NODE_ENV, undefined)
  const mac = cliEnv('darwin', '/ud', { HOME: '/Users/me', PATH: '/evil', ORCA_PANE: 'pane' })
  assert.deepEqual(mac, { HOME: '/Users/me', PATH: '/usr/bin:/bin', ORCA_USER_DATA_PATH: '/ud' })
})

test('openUrlCommand opens bot links with the platform opener', () => {
  const url = 'orca://bot/abc-1?botItem=12'
  assert.deepEqual(openUrlCommand(url, 'darwin', {}), { cmd: '/usr/bin/open', args: [url] })
  assert.deepEqual(openUrlCommand(url, 'linux', {}), { cmd: 'xdg-open', args: [url] })
  assert.deepEqual(openUrlCommand(url, 'win32', { ComSpec: 'C:\\Windows\\System32\\cmd.exe' }), { cmd: 'C:\\Windows\\System32\\cmd.exe', args: ['/d', '/s', '/c', 'start', '', url] })
  assert.equal(openUrlCommand(url, 'win32', {}).cmd, 'cmd.exe')
})

test('cliCommand runs .exe directly and quotes .cmd launches safely', () => {
  const exe = 'C:\\Program Files\\Orca\\bin\\orca.exe'
  assert.deepEqual(cliCommand(exe, ['bot', 'list'], 'win32', {}), { cmd: exe, args: ['bot', 'list'] })
  const cmd = cliCommand('C:\\Program Files\\Orca\\bin\\orca.cmd', ['bot', 'list', 'hello world', '--json'], 'win32', { ComSpec: 'C:\\Windows\\System32\\cmd.exe' })
  assert.equal(cmd.cmd, 'C:\\Windows\\System32\\cmd.exe')
  assert.deepEqual(cmd.args, ['/d', '/s', '/v:off', '/c', '""C:\\Program Files\\Orca\\bin\\orca.cmd" "bot" "list" "hello world" "--json""'])
  assert.equal(cmd.windowsVerbatimArguments, true)
  assert.throws(() => cliCommand('C:\\Orca\\bin\\orca.cmd', ['rename', '100% done'], 'win32', {}), /unsafe/)
  assert.throws(() => cliCommand('C:\\Orca\\bin\\orca.cmd', ['say "hi"'], 'win32', {}), /unsafe/)
  assert.throws(() => cliCommand('C:\\Orca\\bin\\orca.cmd', ['line\nbreak'], 'win32', {}), /unsafe/)
})
