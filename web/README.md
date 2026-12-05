# Watchvane web foundation

This first increment provides a static provider directory with search, category and region hints, local IndexedDB favorites, system appearance, and privacy information. It links to official provider websites rather than embedding playback. No account, runtime package, external font, tracker or backend is needed.

## Development

Use Node 22 and Python 3.12 or a compatible supported version. CI pins Ubuntu 24.04 for the selected Playwright browser build, and exact Node/Python patch releases.

```sh
node --test web/tests/*.test.mjs
node scripts/build_web.mjs
python3 -m http.server 8000 --directory web/dist
```

Open http://localhost:8000. The build copies the canonical native catalogue and existing shared brand tokens and vector mark. Do not manually edit generated output. Cloudflare Pages can eventually serve `web/dist`; the `_headers` file is prepared but production HTTPS and headers are not yet verified. No deployment is configured.

The hosted web workflow checks syntax, unit tests, shared catalogue, compressed shell budget, Chromium/Firefox/WebKit at five widths and both schemes, keyboard favorites, local persistence, filters, unavailable data/storage states and no third-party requests. Install the pinned browser test dependencies in a virtual environment and run `python3 web/tests/browser_smoke.py` after building to repeat those checks.

Functional browser tests retain strict CSP and unfiltered console/page error checks. Screenshot capture uses a separate page because the WebKit automation tool inserts a temporary stylesheet; the known screenshot-only diagnostic is isolated there, with no CSP bypass or policy relaxation.

Full library, import/export, discovery API integration, offline service worker, automated axe/Lighthouse audits, manual screen-reader verification, formal naming clearance, and production deployment remain separate roadmap milestones. Favorites can be lost if browser data is cleared. No implicit sync.
