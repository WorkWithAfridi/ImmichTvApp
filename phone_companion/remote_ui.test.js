import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const [html, app] = await Promise.all([
  readFile(new URL('./index.html', import.meta.url), 'utf8'),
  readFile(new URL('./app.js', import.meta.url), 'utf8'),
]);

test('hosted remote hides text entry until the TV reports a focused text field', () => {
  assert.match(html, /id="remoteTextGroup" hidden/);
  assert.match(app, /result\.phase === 'active' && result\.textEntryActive === true/);
  assert.match(app, /remoteTextGroup\.hidden = !active/);
});

test('hosted remote clears text and hides controls when focus or connection is lost', () => {
  assert.match(app, /if \(!active\) remoteText\.value = ''/);
  assert.match(app, /setRemoteTextEntryActive\(false\)/);
});
