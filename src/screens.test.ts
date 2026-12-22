import { assert, test } from 'orca/testing'
import { normalizeScreens, parseScreens } from './screens'

test('screen preferences: parse stored JSON and drop invalid entries', () => {
  assert.deepEqual(normalizeScreens('{"a:1":{"visible":false,"style":"sidebar"},"d":{"style":"right"},"b":{"style":"bad"},"bad key":{"visible":false},"c":null}'), {
    'a:1': { visible: false, style: 'sidebar' },
    d: { visible: true, style: 'right' },
    b: { visible: true, style: 'inherit' }
  })
  assert.deepEqual(normalizeScreens('{bad'), {})
  assert.equal(normalizeScreens([]), undefined)
  assert.equal(normalizeScreens(3), undefined)
  assert.deepEqual(parseScreens('[1]'), {})
})
