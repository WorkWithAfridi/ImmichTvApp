import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const [html, app, css] = await Promise.all([
  readFile(new URL('./index.html', import.meta.url), 'utf8'),
  readFile(new URL('./app.js', import.meta.url), 'utf8'),
  readFile(new URL('./styles.css', import.meta.url), 'utf8'),
]);

test('typing shows only while the TV reports a focused text field', () => {
  assert.match(html, /id="remoteTextGroup"[^>]*hidden/);
  assert.match(app, /active: active && result\.textEntryActive === true/);
  assert.match(app, /remoteTextGroup\.hidden = true/);
});

test('typing is cleared when focus moves, the field changes or the session ends', () => {
  assert.match(app, /if \(!active\) \{[\s\S]*?remoteText\.value = '';/);
  assert.match(app, /if \(field !== state\.textField\) \{[\s\S]*?remoteText\.value = '';/);
  assert.match(app, /applyTextEntry\(\{ active: false \}\)/);
  assert.match(app, /pagehide[\s\S]*remoteText\.value = ''/);
});

test('password and PIN fields are masked on the phone', () => {
  assert.match(app, /obscured \? 'password' : 'text'/);
  assert.match(app, /numeric \? 'numeric' : 'text'/);
});

test('commands are sent one at a time, in order, without locking the controls', () => {
  assert.match(app, /state\.queue\.then\(\(\) => send\(build\)\)/);
  assert.doesNotMatch(app, /button\.disabled = !enabled/);
});

test('the page uses ZORA grays only', () => {
  const colors = [...css.matchAll(/#([0-9a-f]{3}|[0-9a-f]{6})\b/gi)].map((m) => m[1].toLowerCase());
  assert.ok(colors.length > 0);
  for (const hex of colors) {
    const full = hex.length === 3 ? [...hex].map((c) => c + c).join('') : hex;
    const [r, g, b] = [0, 2, 4].map((i) => full.slice(i, i + 2));
    assert.ok(r === g && g === b, `#${hex} is not a gray`);
  }
  for (const [, fill] of html.matchAll(/fill="#([0-9a-f]{6})"/gi)) {
    assert.ok(fill.slice(0, 2) === fill.slice(2, 4) && fill.slice(2, 4) === fill.slice(4), `#${fill} is not a gray`);
  }
});
