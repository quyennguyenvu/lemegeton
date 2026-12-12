// Loaded in <head> so a saved theme applies before first paint. No saved theme means follow the system.
(() => {
  const root = document.documentElement;
  try {
    const saved = localStorage.getItem('theme');
    if (saved === 'light' || saved === 'dark') root.dataset.theme = saved;
  } catch {}
  document.addEventListener('click', (e) => {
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
    // A Copy button copies the <code> just before it; where the clipboard is refused, the code stays click-to-select.
    const btn = e.target.closest('.copy');
    if (!btn) return;
    navigator.clipboard?.writeText(btn.previousElementSibling.textContent).then(() => {
      btn.textContent = 'Copied';
      setTimeout(() => { btn.textContent = 'Copy'; }, 1500);
    }, () => {});
  });

  // Just enough shell highlighting for install.sh. Leftmost match wins, so a quote or # inside a string stays string.
  const TOKEN = /(?<=^|\s)#.*$|'[^']*'|"(?:[^"\\]|\\.)*"|\$\{[^}]*\}|\$\(|\$\w+|\$[#?@*!$]|\b(?:if|then|else|elif|fi|case|esac|in|for|while|until|do|done|set|trap|exit|return|local)\b|\|\||&&|[|;&]/gm;
  const kind = (t) => (t[0] === '#' ? 'c' : t[0] === "'" || t[0] === '"' ? 's' : t[0] === '$' ? 'v' : /\w/.test(t[0]) ? 'k' : 'o');
  function highlight(code, line) {
    let at = 0;
    for (const m of line.matchAll(TOKEN)) {
      code.append(line.slice(at, m.index));
      const span = document.createElement('span');
      span.className = kind(m[0]);
      span.textContent = m[0];
      code.append(span);
      at = m.index + m[0].length;
    }
    code.append(line.slice(at));
  }

  let dialog, mouseOpener;
  function showScript(src, viewUrl, opener) {
    mouseOpener = opener;
    if (!dialog) {
      dialog = document.createElement('dialog');
      dialog.className = 'script-dialog';
      dialog.setAttribute('aria-labelledby', 'script-title');
      dialog.innerHTML = '<div class="script-box"><div class="script-head"><h2 id="script-title">install.sh</h2>'
        + '<button class="dialog-close" type="button" aria-label="Close">Close</button></div>'
        + '<pre><code></code></pre>'
        + '<p class="muted">This is the whole installer. <a class="script-view">View on GitHub</a></p></div>';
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
      code.textContent = 'Loading...';
      fetch(src)
        .then((r) => (r.ok ? r.text() : Promise.reject(r.status)))
        .then((text) => {
          code.textContent = '';
          for (const line of text.replace(/\n$/, '').split('\n')) highlight(code, line + '\n');
          code.dataset.loaded = '1';
        }, () => { code.textContent = 'Could not load the script here. Use "View on GitHub" below.'; });
    }
    dialog.showModal();
  }
})();
