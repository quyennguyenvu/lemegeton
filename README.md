# Lemegeton

The site for [Goetia](https://github.com/quyennguyenvu/goetia), [Agares](https://github.com/quyennguyenvu/agares) and [Vassago](https://github.com/quyennguyenvu/vassago): static HTML, no build step, served by GitHub Pages from `main`.

## Pages

- `index.html`: Home, with the three apps and the Support section.
- `goetia/`, `agares/`, `vassago/`: one page per app, screenshots and selling points.
- `assets/site.css`: shared styles and colors.
- `assets/download.js`: points Download buttons at the latest installer and shows its version. Without it the buttons open the release page.
- `assets/site.js`: the light/dark toggle (pages follow the system until a visitor picks a theme) and the Copy buttons.

## Edit

- Tip QR: replace `assets/vietqr.png` (currently a "no image" placeholder); all four pages use it. Fill in the bank fields in the `#support` section of `index.html`.
- Once builds are notarized, delete the `#first-launch` section from `index.html` and the "Apple could not verify" `<details>` from each app page's Install section.
- App pages are written for the site, not copied from the READMEs. When an app gains a feature worth showing, add a feature row or a chip to its page.

## Check

```bash
node scripts/test-download.js
bash scripts/check-links.sh
python3 -m http.server 8765   # then open http://localhost:8765/
```

The test covers which release file each button picks. The link check needs every local file to exist and every remote link to answer 200. Preview through the server: `download.js` is a module and does not load from `file://`.

## Publish

Push to `quyennguyenvu/lemegeton`, then enable Pages under Settings → Pages (branch `main`, folder `/`).
