// Run: node scripts/test-highlight.js
// site.js is a classic script, so its TOKEN and kind lines are read from the source.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const src = readFileSync(new URL('../assets/site.js', import.meta.url), 'utf8');
const TOKEN = eval(src.match(/const TOKEN = (\/.*\/gm);/)[1]);
const kind = eval(src.match(/const kind = (.*);\n/)[1]);

// Same walk as highlight() in site.js, returning [class or null, text] pairs.
function split(line) {
  const out = [];
  let at = 0;
  for (const m of line.matchAll(TOKEN)) {
    if (m.index > at) out.push([null, line.slice(at, m.index)]);
    out.push([kind(m[0]), m[0]]);
    at = m.index + m[0].length;
  }
  if (at < line.length) out.push([null, line.slice(at)]);
  return out;
}
const marked = (line) => split(line).filter(([c]) => c).map(([c, t]) => `${c}:${t}`);

// Highlighting never adds, drops or reorders a character of the real script.
for (const line of readFileSync(new URL('../install.sh', import.meta.url), 'utf8').split('\n')) {
  assert.equal(split(line).map(([, t]) => t).join(''), line);
}

assert.deepEqual(marked('# note'), ['c:# note']);
assert.deepEqual(marked('case "$app" in'), ['k:case', 's:"$app"', 'k:in']);
assert.deepEqual(marked("x='a # b'"), ["s:'a # b'"]);
assert.deepEqual(marked('echo $#; foo && bar | baz'), ['v:$#', 'o:;', 'o:&&', 'o:|']);
assert.deepEqual(marked('field=${1:-} $(date)'), ['v:${1:-}', 'v:$(']);
assert.deepEqual(marked('field=1'), []);
console.log('highlight ok');
