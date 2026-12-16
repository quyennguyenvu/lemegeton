// Run: node scripts/test-lang.js
// site.js is a classic script, so pickLang() is read from the source.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');
const pickLang = eval(`(${read('assets/site.js').match(/function pickLang\(saved, system\) \{[\s\S]*?\n  \}/)[0]})`);

// a saved choice wins over the system
assert.equal(pickLang('vi', 'en-US'), 'vi');
assert.equal(pickLang('en', 'vi-VN'), 'en');
// no saved choice: the system's language, when it is one of the two
assert.equal(pickLang(null, 'vi-VN'), 'vi');
assert.equal(pickLang(null, 'vi'), 'vi');
assert.equal(pickLang(null, 'en-GB'), 'en');
// any other language, a junk saved value or no language at all falls back
assert.equal(pickLang(null, 'fr-FR'), 'en');
assert.equal(pickLang(null, 'vie'), 'en');
assert.equal(pickLang('fr', 'vi-VN'), 'vi');
assert.equal(pickLang(null, undefined), 'en');

for (const page of ['index.html', 'goetia/index.html', 'agares/index.html', 'vassago/index.html']) {
  const html = read(page).replace(/<html[^>]*>/, '');
  // Every English string has a Vietnamese twin.
  const count = (lang) => html.split(` lang="${lang}"`).length - 1;
  assert.ok(count('vi') > 0, `${page}: no Vietnamese`);
  assert.equal(count('en'), count('vi'), `${page}: lang="en" and lang="vi" counts differ`);
  // So does every alt text and aria-label, in data-vi. The language button names both languages itself.
  for (const tag of html.match(/<[a-z][^>]*>/g)) {
    if (/ (alt="[^"]|aria-label=")/.test(tag) && !tag.includes('class="lang-toggle"')) {
      assert.match(tag, / data-vi="[^"]/, `${page}: no data-vi on ${tag}`);
    }
  }
}
console.log('lang ok');
