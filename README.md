# Lemegeton

The site for [Goetia](https://github.com/quyennguyenvu/goetia), [Agares](https://github.com/quyennguyenvu/agares) and [Vassago](https://github.com/quyennguyenvu/vassago): static HTML, no build step, served by GitHub Pages from `main`.

## Pages

- `index.html`: Home, with the three apps and the Support section.
- `goetia/`, `agares/`, `vassago/`: one page per app, screenshots and selling points.
- `assets/site.css`: shared styles and colors.
- `assets/download.js`: points Download buttons at the latest installer and shows its version. Without it the buttons open the release page.
- `assets/site.js`: the light/dark toggle (pages follow the system until a visitor picks a theme), the English/Vietnamese toggle (a saved choice wins; without one a Vietnamese system gets Vietnamese and every other gets English), the Copy buttons, and the "Read the script" dialog, which shows `install.sh` as code instead of downloading it. Without JavaScript that link opens the script in GitHub's viewer.
- `install.sh`: the one-line Mac installer, `curl -fsSL https://lemegeton.app/install.sh | sh -s <app>`. It installs the latest release with no "Apple could not verify" block, because curl downloads carry no quarantine flag, and refuses to install when the checksum does not match the release's `SHA256SUMS.txt`, or when the new app is not signed like the one installed. Goetia, Agares and Vassago each ship a copy of it, byte for byte, for their own in-app update, and a test in each fails when its copy differs.
- `CNAME`: the custom domain, `lemegeton.app`.

## Edit

- Tip QR: `assets/vietqr.png`, used by all four pages. The bank name, holder and number are in the `#support` section of `index.html`.
- Install is command-first: each app page's hero and Home's `#install` lead with the one-line installer; the Download buttons live in "Or download the .dmg", together with the "Allow it once" step (Open Anyway or `xattr`) that a download needs. Once builds are notarized, drop that step; the installer can stay.
- Every page holds both languages: each visible string is a `<span lang="en">` next to its `<span lang="vi">`, and CSS shows the one that matches `<html lang>`. An `alt` or `aria-label` stays in English with its Vietnamese in `data-vi`. Add both when you add text. Without JavaScript the page is English.
- App pages are written for the site, not copied from the READMEs. When an app gains a feature worth showing, add a feature row or a chip to its page.

## Check

```bash
node scripts/test-download.js
node scripts/test-highlight.js
node scripts/test-lang.js
bash scripts/test-install.sh
bash scripts/check-links.sh
python3 -m http.server 8765   # then open http://localhost:8765/
LEMEGETON_DIR=$(mktemp -d) LEMEGETON_OPEN=0 sh install.sh vassago   # installer, into a throwaway folder
```

The tests cover which release file each button picks, that the script dialog's highlighter keeps every character of `install.sh`, which language a visitor gets and that no page has an English string, `alt` or `aria-label` without its Vietnamese, and that the installer refuses a download with a wrong checksum, keeps the old app when the copy fails or the script arrives cut off, refuses an app signed unlike the one installed, waits for the go-ahead of an app that updates itself, opens an app again that it quit for a swap that then failed, and picks Goetia's build by the Mac's chip. The installer test needs a Mac and runs offline against a fake release. The link check needs every local file to exist, every `#anchor` to have its id, and every remote link to answer 200. Preview through the server: `download.js` is a module and does not load from `file://`.

GitHub Actions runs the Node tests and the link check on every push (`.github/workflows/check.yml`), and the installer test on a Mac runner when the installer changes (`.github/workflows/check-installer.yml`). A failure is reported but does not stop Pages from publishing `main`.

## Publish

Push to `quyennguyenvu/lemegeton`, then enable Pages under Settings → Pages (branch `main`, folder `/`).

## Visitors

- Page views: Cloudflare Web Analytics and GoatCounter (`lemegeton.goatcounter.com`), both on every page and neither using cookies.
- Clicks: GoatCounter counts every element with `data-goatcounter-click`, named `<app>/<action>`: `copy-install` (the one-line installer), `download-<asset>` (a Download button) and `copy-allow` (the `xattr` line, a sign the download got as far as opening). Tag a new Copy or Download button the same way.
- Downloads: `bash scripts/downloads.sh` prints each release's installer downloads and `install.sh` runs, from GitHub's counters. These include the apps' own updates and any test installs.
- Which app draws the most interest: in GoatCounter, compare the views of `/goetia/`, `/agares/` and `/vassago/` and the click events that start with each app's name, then compare those with the TOTAL rows of `downloads.sh`.
