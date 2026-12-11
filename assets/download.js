// Points each Download link at the latest installer itself; without this script the links open the release page.
const KINDS = {
  mac: /\.dmg$/i,
  'mac-arm64': /-arm64\.dmg$/i,
  'mac-x64': /-x64\.dmg$/i,
  win: /\.exe$/i,
};

export function pickAsset(assets, kind) {
  const rule = KINDS[kind];
  return rule && assets?.find((a) => rule.test(a.name));
}

if (typeof document !== 'undefined') {
  const links = [...document.querySelectorAll('a[data-repo]')];
  for (const repo of new Set(links.map((a) => a.dataset.repo))) {
    fetch(`https://api.github.com/repos/quyennguyenvu/${repo}/releases/latest`)
      .then((r) => (r.ok ? r.json() : Promise.reject(r.status)))
      .then((release) => {
        for (const a of links.filter((l) => l.dataset.repo === repo)) {
          const asset = pickAsset(release.assets, a.dataset.asset);
          if (asset) a.href = asset.browser_download_url;
        }
        for (const el of document.querySelectorAll(`[data-version="${repo}"]`)) el.textContent = release.tag_name;
      })
      .catch(() => {});
  }
}
