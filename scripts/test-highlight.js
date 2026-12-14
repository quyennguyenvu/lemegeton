// Run: node scripts/test-highlight.js
// site.js is a classic script, so its TOKEN, kind and split() are read from the source.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const src = readFileSync(new URL('../assets/site.js', import.meta.url), 'utf8');
const TOKEN = eval(src.match(/const TOKEN = (\/.*\/gm);/)[1]);
const kind = eval(src.match(/const kind = (.*);\n/)[1]);

// The walk highlight() renders: [class or null, text] pairs.
const split = eval(`(${src.match(/function split\(line\) \{[\s\S]*?\n  \}/)[0]})`);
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
