// Loaded in <head> so a saved theme and language apply before first paint. No saved theme means follow the system.
(() => {
  const root = document.documentElement;
  let lang;
  try {
    const saved = localStorage.getItem('theme');
    if (saved === 'light' || saved === 'dark') root.dataset.theme = saved;
    lang = localStorage.getItem('lang');
  } catch {}
  // A saved language wins; without one, Vietnamese when the system is, English for any other.
  // scripts/test-lang.js runs this function.
  function pickLang(saved, system) {
    if (saved === 'en' || saved === 'vi') return saved;
    return /^vi\b/i.test(system) ? 'vi' : 'en';
  }
  // CSS shows the text marked with the language on <html>. alt and aria-label can't hold both,
  // so they carry the English, with the Vietnamese in data-vi.
  function setLang(to) {
    root.lang = to;
    for (const el of document.querySelectorAll('[data-vi]')) {
      const attr = el.hasAttribute('alt') ? 'alt' : 'aria-label';
      el.dataset.en ??= el.getAttribute(attr);
      el.setAttribute(attr, to === 'vi' ? el.dataset.vi : el.dataset.en);
    }
  }
  setLang(pickLang(lang, navigator.language));
  const both = (en, vi) => `<span lang="en">${en}</span><span lang="vi">${vi}</span>`;
  document.addEventListener('click', (e) => {
    if (e.target.closest('.lang-toggle')) {
      setLang(root.lang === 'vi' ? 'en' : 'vi');
      try { localStorage.setItem('lang', root.lang); } catch {}
      return;
    }
    if (e.target.closest('.theme-toggle')) {
      const dark = root.dataset.theme ? root.dataset.theme === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
      root.dataset.theme = dark ? 'light' : 'dark';
      try { localStorage.setItem('theme', root.dataset.theme); } catch {}
      return;
    }
    // "Read the script" shows install.sh in a dialog; the link itself (GitHub's viewer) is the no-script fallback.
    const read = e.target.closest('.read-script');
    if (read) {
      e.preventDefault();
      // detail is 0 for a keyboard activation; only a mouse opener drops focus on close.
      showScript(read.dataset.src, read.href, e.detail ? read : null);
      return;
    }
    const tab = e.target.closest('[role="tab"]');
    if (tab) {
      select(tab);
      return;
    }
    const zoomer = e.target.closest('.zoom');
    if (zoomer) {
      showShot(zoomer.parentElement, e.detail ? zoomer : null);
      return;
    }
    // A Copy button copies the <code> just before it; where the clipboard is refused, the code stays click-to-select.
    const btn = e.target.closest('.copy');
    if (!btn) return;
    navigator.clipboard?.writeText(btn.previousElementSibling.textContent).then(() => {
      btn.innerHTML = both('Copied', 'Đã sao chép');
      setTimeout(() => { btn.innerHTML = both('Copy', 'Sao chép'); }, 1500);
    }, () => {});
  });

  // Tabs: each tab shows the panel it controls. Without this script every panel stays visible.
  function select(tab, focus) {
    for (const t of tab.closest('[role="tablist"]').querySelectorAll('[role="tab"]')) {
      const on = t === tab;
      t.setAttribute('aria-selected', on);
      t.tabIndex = on ? 0 : -1;
      document.getElementById(t.getAttribute('aria-controls')).hidden = !on;
    }
    if (focus) tab.focus();
  }
  // A link to a panel's id, such as #install, opens its tab.
  function selectHash() {
    const id = location.hash.slice(1);
    const tab = id && document.querySelector(`[role="tab"][aria-controls="${CSS.escape(id)}"]`);
    if (!tab) return;
    select(tab);
    tab.scrollIntoView({ block: 'center' });
  }
  document.addEventListener('DOMContentLoaded', () => {
    for (const tab of document.querySelectorAll('[role="tab"][aria-selected="true"]')) select(tab);
    // The one-line installer is Mac only: on Windows, open the marked tab, put the marked steps first,
    // and send the marked links to their Windows steps.
    if (/Windows/.test(navigator.userAgent)) {
      for (const el of document.querySelectorAll('[data-windows-first]')) {
        if (el.getAttribute('role') === 'tab') select(el);
        else el.parentElement.prepend(el);
      }
      for (const a of document.querySelectorAll('[data-windows-href]')) a.href = a.dataset.windowsHref;
    }
    selectHash();
    // A feature tile with a screenshot gets a button over the whole card that opens the shot full size.
    for (const tile of document.querySelectorAll('.tile')) {
      if (!tile.querySelector('.tile-shot img')) continue;
      const zoomer = document.createElement('button');
      zoomer.type = 'button';
      zoomer.className = 'zoom';
      const title = (l) => tile.querySelector(`h2 [lang="${l}"]`).textContent;
      zoomer.setAttribute('aria-label', `${title('en')}: view the screenshot full size`);
      zoomer.dataset.vi = `${title('vi')}: xem ảnh chụp ở kích thước đầy đủ`;
      tile.append(zoomer);
    }
    // The first call ran in <head>, before any element with data-vi existed.
    setLang(root.lang);
  });
  addEventListener('hashchange', selectHash);
  // The glow on a feature tile follows the pointer.
  document.addEventListener('pointermove', (e) => {
    const tile = e.target.closest?.('.tile');
    if (!tile) return;
    const box = tile.getBoundingClientRect();
    tile.style.setProperty('--mx', `${e.clientX - box.left}px`);
    tile.style.setProperty('--my', `${e.clientY - box.top}px`);
  });
  document.addEventListener('keydown', (e) => {
    const tab = e.target.closest?.('[role="tab"]');
    if (!tab) return;
    const tabs = [...tab.closest('[role="tablist"]').querySelectorAll('[role="tab"]')];
    const i = tabs.indexOf(tab);
    const next = { ArrowRight: i + 1, ArrowDown: i + 1, ArrowLeft: i - 1, ArrowUp: i - 1, Home: 0, End: tabs.length - 1 }[e.key];
    if (next === undefined) return;
    e.preventDefault();
    select(tabs[(next + tabs.length) % tabs.length], true);
  });

  // Just enough shell highlighting for install.sh. Leftmost match wins, so a quote or # inside a string stays string.
  const TOKEN = /(?<=^|\s)#.*$|'[^']*'|"(?:[^"\\]|\\.)*"|\$\{[^}]*\}|\$\(|\$\w+|\$[#?@*!$]|\b(?:if|then|else|elif|fi|case|esac|in|for|while|until|do|done|set|trap|exit|return|local)\b|\|\||&&|[|;&]/gm;
  const kind = (t) => (t[0] === '#' ? 'c' : t[0] === "'" || t[0] === '"' ? 's' : t[0] === '$' ? 'v' : /\w/.test(t[0]) ? 'k' : 'o');
  // [class or null, text] pairs that join back into the line. scripts/test-highlight.js runs this function.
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
  function highlight(code, line) {
    for (const [cls, text] of split(line)) {
      if (!cls) { code.append(text); continue; }
      const span = document.createElement('span');
      span.className = cls;
      span.textContent = text;
      code.append(span);
    }
  }

  let dialog, mouseOpener;
  function showScript(src, viewUrl, opener) {
    mouseOpener = opener;
    if (!dialog) {
      dialog = document.createElement('dialog');
      dialog.className = 'script-dialog';
      dialog.setAttribute('aria-labelledby', 'script-title');
      dialog.innerHTML = '<div class="script-box"><div class="script-head"><h2 id="script-title">install.sh</h2>'
        + `<button class="dialog-close" type="button">${both('Close', 'Đóng')}</button></div>`
        + '<pre><code></code></pre>'
        + `<p class="muted">${both('This is the whole installer.', 'Đây là toàn bộ trình cài đặt.')} <a class="script-view">${both('View on GitHub', 'Xem trên GitHub')}</a></p></div>`;
      dialog.querySelector('.script-view').href = viewUrl;
      // A click on the backdrop lands on the dialog itself, outside .script-box.
      dialog.addEventListener('click', (ev) => {
        if (ev.target === dialog || ev.target.closest('.dialog-close')) dialog.close();
      });
      // Closing returns focus to the link and Chrome paints it as keyboard focus.
      dialog.addEventListener('close', () => mouseOpener?.blur());
      document.body.append(dialog);
    }
    const code = dialog.querySelector('code');
    if (!code.dataset.loaded) {
      code.innerHTML = both('Loading...', 'Đang tải...');
      fetch(src)
        .then((r) => (r.ok ? r.text() : Promise.reject(r.status)))
        .then((text) => {
          code.textContent = '';
          for (const line of text.replace(/\n$/, '').split('\n')) highlight(code, line + '\n');
          code.dataset.loaded = '1';
        }, () => { code.innerHTML = both('Could not load the script here. Use "View on GitHub" below.', 'Không tải được tập lệnh ở đây. Hãy dùng "Xem trên GitHub" bên dưới.'); });
    }
    dialog.showModal();
  }

  let zoom;
  function showShot(tile, opener) {
    mouseOpener = opener;
    if (!zoom) {
      zoom = document.createElement('dialog');
      zoom.className = 'zoom-dialog';
      zoom.innerHTML = `<button class="dialog-close" type="button">${both('Close', 'Đóng')}</button><img alt="">`;
      // Anything closes it: the backdrop, the picture or the button.
      zoom.addEventListener('click', () => zoom.close());
      zoom.addEventListener('close', () => mouseOpener?.blur());
      document.body.append(zoom);
    }
    // In a light and dark pair, only the one on screen has an offsetParent.
    const shot = [...tile.querySelectorAll('.tile-shot img')].find((img) => img.offsetParent);
    const img = zoom.querySelector('img');
    img.src = shot.src;
    img.alt = shot.alt;
    img.className = shot.className;
    zoom.showModal();
  }
})();
