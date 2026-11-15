# Image Prep for Watercolor Show Submissions

A client-side web application that prepares watercolor painting images for juried-show submissions. Defaults match the Florida Watercolor Society (FWS) published requirements. Built for Carol Gallion.

This is an independent, free utility — not affiliated with, endorsed by, or sponsored by the Florida Watercolor Society or any other organization.

## For Carol (Non-Technical Users)

**Getting started is simple:**

1. Open `index.html` by double-clicking it — it opens in your web browser
2. Drop your painting image onto the upload area (or click to choose a file)
3. Enter your painting title and entry number (#1 or #2)
4. Click **"Prepare My Image"**
5. Click **"Download"** to save the ready-to-submit file

The default output meets FWS juried-show specs: **1920 px** longest side, under **5 MB**, Baseline JPEG, sRGB, 72 DPI. If a specific show's prospectus lists different requirements, use the **Advanced settings** panel on the Painting Details step to override the longest-side pixels, max file size, and/or DPI.

The tool surfaces two non-blocking warnings so nothing gets submitted by surprise:

- **Small image warning** — at upload time, if the image's longest side is under **1800 px** (the FWS juried-show minimum), a note appears recommending a higher-resolution scan or re-photo.
- **Title character warning** — under the filename preview, if the title contains `&`, `'`, `"`, `/`, `\`, or `:`, a note appears listing them (some are removed from the filename; all occasionally trip up art-submission upload sites).

For detailed instructions, open `help.html` in your browser or click the "Help" link inside the app.

**Tip:** on the results screen, click either the Original or Processed thumbnail to expand it. Scroll to zoom, drag to pan, Esc or click the dark background to close.

**Important:** Keep `index.html` and `app.js` in the same folder — the tool needs both files.

Your images never leave your computer. All processing happens locally in your browser.

If a TIFF or other image cannot be decoded by your browser, the tool now tells you and suggests retrying with JPEG or PNG.

---

## Technical Documentation

### Architecture

The application is a zero-dependency, client-side single-page app. Runtime code is `index.html` + `app.js`; the rest supports docs, tests, and build tasks:

| File | Purpose |
|------|---------|
| `index.html` | HTML structure + CSS styling, references `app.js` |
| `app.js` | All application logic (state, image processing, DOM manipulation) |
| `help.html` | User-facing help guide |
| `app.test.js` | Jest test suite (124 tests) |
| `Makefile` | Build, test, and run targets |
| `favicons/` | Favicon sources (SVG + ICO + 16/32/48/180/192/512 PNG) and `build.py` for regeneration |

`app.js` uses a UMD-style IIFE pattern:
- In the browser: exports to `window.FWSApp`
- In Node.js: exports via `module.exports` (for testing)

No build step, no bundler, no framework. Opens directly from the filesystem via `file://`.

**Domain:** [fwsresize.app](https://fwsresize.app) — registered via GCP Cloud Domains, DNS managed by Cloud DNS.

### Image Processing Pipeline

When the user clicks "Prepare My Image," the following steps run in sequence:

1. **Read settings** — `parseAdvanced()` reads the Advanced panel's three input fields (longest-side pixels, max file size MB, DPI) and falls back to `DEFAULT_TARGET_SIZE` (1920), `DEFAULT_MAX_BYTES` (5 MB), and `DEFAULT_DPI` (72) when an input is blank, non-numeric, or out of range. DPI is clamped to the JFIF 16-bit range (1–65535).

2. **Resize** — `calcResize()` computes target dimensions. The longest side is scaled to the parsed target size. Images smaller than the target are not upscaled.

3. **Canvas render** — A `<canvas>` element is created at the target dimensions. `ctx.drawImage()` renders the source image scaled to fit. Canvas output is inherently sRGB.

4. **JPEG export with size control** — `canvas.toBlob(cb, 'image/jpeg', quality)` produces a baseline JPEG. Starting quality is 0.92. The encoder then moves in whichever direction uses the budget best:
   - **If the starting blob exceeds the cap,** quality is stepped down by 0.05 and retried, clamped to a floor of 0.30. If the final blob is still over the cap at the floor, a warning is surfaced on the results page so the user knows the cap wasn't met (rather than silently shipping an over-cap file).
   - **If the starting blob fits under the cap,** quality is stepped up by 0.02 (ceiling 1.00) as long as the next encode also fits. This uses the remaining budget for maximum JPEG fidelity instead of shipping a file far smaller than the cap allows.

5. **DPI metadata stamping** — `patchDPIBytes(bytes, dpi)` directly manipulates the JPEG binary to set the chosen DPI in the JFIF APP0 header:
   - Byte 13: `0x01` (units = dots per inch)
   - Bytes 14–15: X density (big-endian); e.g. `0x00 0x48` for 72 DPI, `0x01 0x2C` for 300 DPI
   - Bytes 16–17: Y density (big-endian, same encoding)
   - If no JFIF APP0 segment exists, one is injected after the SOI marker.

6. **Filename construction** — `buildFilename(title, entryNum)` uses the configurable `config.lastName` and `config.firstName` to produce `GALLIONcarol#N_Title.jpg` (default), sanitizing characters that are invalid in downloaded filenames.

7. **Download** — A blob URL is created via `URL.createObjectURL()` and assigned to an `<a download>` element.

### Key Functions

| Function | Type | Description |
|----------|------|-------------|
| `getConfig()` | Pure | Returns current artist name config |
| `setConfig(opts)` | Pure | Updates `lastName` and/or `firstName` for filename generation |
| `formatSize(bytes)` | Pure | Formats byte count as B/KB/MB string |
| `sanitizeTitle(title)` | Pure | Removes filename-invalid characters and trims trailing dots/spaces |
| `buildFilename(title, entryNum)` | Pure | Constructs FWS-format filename |
| `findProblemTitleChars(title)` | Pure | Returns which of `PROBLEM_TITLE_CHARS` appear in the title (powers the title-character warning) |
| `calcResize(w, h, target)` | Pure | Computes target dimensions, scale factor, and whether downscaling occurred |
| `parseAdvanced(rawTargetSize, rawMaxMb, rawDpi)` | Pure | Parses the Advanced panel inputs; returns `{ targetSize, maxBytes, dpi }` with defaults on blank/invalid/out-of-range input |
| `patchDPIBytes(uint8array, dpi)` | Pure | Patches or injects JFIF APP0 density metadata (defaults to 72 DPI when `dpi` is omitted) |
| `patchDPI(blob, dpi)` | Async | Blob wrapper around `patchDPIBytes` |
| `canvasToBlob(canvas, quality)` | Async | Promise wrapper for `canvas.toBlob()` |
| `exportWithSizeLimit(canvas, max)` | Async | Exports a JPEG whose size fits `max`: steps quality down from 0.92 when oversized, or steps it up (toward 1.00) to use remaining budget |
| `selectEntry(num)` | DOM | Updates state and UI for entry number |
| `goToStep(step)` | DOM | Navigates wizard steps, validates prerequisites |
| `handleFile(file)` | DOM | Validates file against `ALLOWED_MIME_TYPES` and `MAX_UPLOAD_BYTES`, then triggers FileReader and Image loading; calls `updateUploadWarning` after decode |
| `updateTitleWarning(title)` | DOM | Shows/hides the under-filename warning listing problematic characters |
| `updateUploadWarning(w, h)` | DOM | Shows/hides the under-preview warning when longest side is below `FWS_MIN_LONGEST_SIDE` |
| `processImage()` | Async/DOM | Full processing pipeline — resize, export, patch, display results |
| `startOver()` | DOM | Resets all state and UI to initial values |
| `initUploadListeners()` | DOM | Binds drag-and-drop, click, and change listeners on upload area |
| `initAppHandlers()` | DOM | Wires buttons and the title input via `addEventListener` so CSP can ban `'unsafe-inline'` on script-src |
| `init()` | DOM | Calls `initUploadListeners`, `initLightbox`, and `initAppHandlers`; auto-runs in the browser on `DOMContentLoaded` |
| `openLightbox(id)` / `closeLightbox()` | DOM | Show/hide the full-viewport image viewer, copying the given `<img>`'s `src` |
| `lightboxZoomBy(factor)` | Pure-ish | Multiplies the lightbox zoom factor (clamped to 0.5–20) and applies the CSS transform |
| `lightboxStartDrag` / `lightboxMoveDrag` / `lightboxEndDrag` | DOM | Pan state machine driven by mouse/touch events |
| `initLightbox()` | DOM | Binds keydown/wheel/mouse/touch listeners for the lightbox |

### State Management

Artist name is held in a closure-scoped `config` object (defaults to Carol Gallion):

```javascript
{ lastName: 'GALLION', firstName: 'carol' }
```

Application state is held in a closure-scoped `state` object:

```javascript
{
  originalFile: null,      // File object from upload
  originalImage: null,     // HTMLImageElement with naturalWidth/Height
  entryNumber: 1,          // 1 or 2
  processedBlobURL: null   // blob: URL for the processed image
}
```

`getState()` exposes the current state for testing. `resetState()` restores defaults and revokes any active blob URL.

Target size, max file size, and DPI are not kept in state — they are read fresh from the Advanced panel's `<input>` elements at process time via `parseAdvanced()`. Defaults (`DEFAULT_TARGET_SIZE = 1920`, `DEFAULT_MAX_BYTES = 5 MB`, `DEFAULT_DPI = 72`) are exported for test access.

Warning thresholds are also constants, exported for test access:

- `FWS_MIN_LONGEST_SIDE = 1800` — upload-time small-image warning fires when `max(width, height)` is below this.
- `PROBLEM_TITLE_CHARS = ['&', "'", '"', '/', '\\', ':']` — title-character warning lists any of these that appear in the typed title.
- `ALLOWED_MIME_TYPES = ['image/jpeg', 'image/png', 'image/tiff']` — anything else is rejected at upload. SVG is deliberately excluded.
- `MAX_UPLOAD_BYTES = 100 * 1024 * 1024` — uploads over 100 MB are rejected before the FileReader runs, to avoid OOMing the tab on base64 inflation.

### Testing

Tests use Jest with jsdom.

```bash
make build         # install dev dependencies
make test          # run tests with coverage report
make run           # open app in browser (WSL)
make clean         # remove node_modules and coverage
```

**Coverage:**

| Metric | Coverage |
|--------|----------|
| Statements | ~96% |
| Lines | ~96% |
| Functions | ~91% |
| Branches | ~89% |

The uncovered paths are the UMD module-format detection (always Node in tests) and the browser auto-bootstrap (`DOMContentLoaded` wiring and the `if (!el) return` guards in `initAppHandlers`).

**Test structure:**

- **Config** — `getConfig`, `setConfig`, config-driven filename generation
- **Pure functions** — `formatSize`, `buildFilename`, `calcResize`, `parseAdvanced`, `findProblemTitleChars`
- **DPI patching** — existing JFIF patching, header injection, non-JPEG passthrough, data integrity
- **Async blob processing** — `patchDPI`, `canvasToBlob`, `exportWithSizeLimit` (quality reduction loop + 0.30 floor, upward iteration toward 1.00 when budget allows, and the stop-before-overshoot boundary)
- **State management** — defaults, reset, blob URL lifecycle
- **DOM interactions** — entry selection, filename preview, step navigation with validation, file upload with mocked FileReader/Image chain, and decode/read error handling
- **Upload listeners** — click, dragover, dragleave, drop (with and without files), file input change
- **End-to-end `processImage`** — default-path processing, Advanced target-size override, Advanced max-bytes override, Advanced DPI override (with byte-level blob verification), small-image warning, sanitized filename, blob URL revocation
- **Warnings** — title-character warning across every problematic character, upload-time FWS 1800 px minimum warning (boundary at exactly 1800, longer-dimension selection, failure clears prior warning, `startOver` clears both)
- **Lightbox** — open/close, zoom clamping, mouse-drag pan, single-finger touch-drag pan, wheel zoom in/out, Escape to close, background-click to close, image-click does not close, two-finger touch ignored
- **Handler wiring** — `initAppHandlers` binds the title input, entry buttons, step navigation, start-over, lightbox close, and result-thumbnail click-to-expand
- **Upload guards** — SVG rejection despite `image/*` prefix, oversize files rejected against `MAX_UPLOAD_BYTES`

### JFIF APP0 Binary Format Reference

The DPI patching code relies on the JFIF specification:

```
Offset  Length  Description
0–1     2       SOI marker: FF D8
2–3     2       APP0 marker: FF E0
4–5     2       Segment length (big-endian, includes these 2 bytes)
6–10    5       Identifier: "JFIF\0" (4A 46 49 46 00)
11      1       Major version
12      1       Minor version
13      1       Units: 00=aspect ratio, 01=DPI, 02=dots/cm
14–15   2       X density (big-endian)
16–17   2       Y density (big-endian)
18      1       Thumbnail width
19      1       Thumbnail height
```

### Browser Compatibility

Requires a modern browser with support for:
- `canvas.toBlob()` (all modern browsers)
- `Blob` constructor and `arrayBuffer()` method
- `URL.createObjectURL()`
- ES5+ (no transpilation needed — code avoids ES6+ syntax)
- `FileReader` API and drag-and-drop events

Tested on: Chrome, Edge, Firefox, Safari (desktop and mobile).

### Project Structure

```
mom/
  index.html          # Main application (HTML + CSS); references app.js?v=DEPLOY_VERSION
  app.js              # Application logic (UMD module)
  help.html           # User-facing help guide
  app.test.js         # Jest test suite (124 tests)
  Makefile            # build, test, run, clean, docker-deploy targets
  package.json        # npm config (test script)
  Dockerfile          # nginx:1.27-alpine image; seds DEPLOY_VERSION into index.html at build
  docker-compose.yml  # Runs the container on $PORT (default 3002)
  default.conf        # nginx cache + security headers (CSP, nosniff, Referrer-Policy, Permissions-Policy)
  favicons/           # favicon.svg/.ico + PNG sizes (copied to web root by Dockerfile); build.py regenerates
  README.md           # This file
  .gitignore          # Ignores node_modules, coverage
```

### Deployment

Deployed to [fwsresize.app](https://fwsresize.app) via Docker + nginx, fronted by Cloudflare.

```bash
make docker-deploy     # rsync to DEPLOY_HOST (default: ssdnodes) and rebuild the container
```

The Makefile computes `VERSION := $(git-sha)-$(timestamp)` locally and passes it as a Docker build-arg. The Dockerfile `sed`s it into `index.html` so every deploy ships a fresh `<script src="app.js?v={VERSION}">`. Combined with the `default.conf` cache policy (no-cache on HTML, `immutable` long cache on JS), a deploy is live immediately in all browsers without manual cache-clearing: the browser revalidates the HTML on next load, sees the new versioned JS URL, and fetches the new JS.

Overrides: `DEPLOY_HOST`, `DEPLOY_PORT`, and `SSH` are all Makefile variables. Default is `ssdnodes` (bc1, SSD Nodes) over `ssh` on `127.0.0.1:3002`; Caddy on bc1 proxies fwsresize.app to it.

#### Cloudflare Web Analytics

Set `CF_ANALYTICS_TOKEN` in your shell before deploying to enable the Cloudflare Web Analytics beacon. The token is created in the Cloudflare dashboard (Web Analytics → Add a site) and is a public beacon ID, not a secret.

```bash
CF_ANALYTICS_TOKEN=your_beacon_token make docker-deploy
```

The Dockerfile substitutes the token into `index.html` and `help.html` at build time. When `CF_ANALYTICS_TOKEN` is unset or empty, the entire `<!-- BEGIN CF_ANALYTICS -->...<!-- END CF_ANALYTICS -->` block is removed and no beacon is loaded. The CSP in `default.conf` always allows `https://static.cloudflareinsights.com` (script) and `https://cloudflareinsights.com` (connect) regardless of build-time toggle, so flipping the token on requires only a redeploy.

#### Plausible Analytics

A self-hosted Plausible beacon (`https://stats.elpasto.app`) is gated by the `PLAUSIBLE_DOMAIN` build arg using the same marker-removal mechanism (`<!-- BEGIN PLAUSIBLE -->...<!-- END PLAUSIBLE -->`). The Makefile defaults it to `fwsresize.app`, so a plain `make docker-deploy` ships the beacon; deploy without it via:

```bash
PLAUSIBLE_DOMAIN= make docker-deploy
```

When empty, the script tag is stripped from both HTML files at build time and no analytics load. The CSP in `default.conf` always allows `https://stats.elpasto.app` (script + connect), so toggling requires only a redeploy.

### Security

The app is entirely client-side (no server code, no auth, no data storage; the only outbound calls are the opt-in analytics beacons described above), so the attack surface is narrow. Hardening applied:

- **Content-Security-Policy** (set in `default.conf`) — `script-src 'self'` with no `'unsafe-inline'`, so any future inline-script regression is blocked by the browser. All handlers are wired through `addEventListener` from `initAppHandlers()`; there are zero `on*=` attributes or inline `<script>` blocks. `img-src 'self' blob: data:` covers the preview (data URL) and processed-image (blob URL) flows. `frame-ancestors 'none'` prevents clickjacking embedding; `object-src 'none'` and `base-uri 'self'` close off a couple of small sinks.
- **Other response headers** — `X-Content-Type-Options: nosniff` (HTML and JS), `Referrer-Policy: no-referrer`, `Permissions-Policy` denying camera/mic/geolocation/FLoC, and `server_tokens off` to hide the nginx version.
- **Upload validation** — `handleFile` checks the MIME type against an allow-list (`image/jpeg`, `image/png`, `image/tiff`) before doing anything with the file. SVG is explicitly rejected even though it matches `image/*`. A 100 MB size cap runs before `FileReader.readAsDataURL`, which would otherwise inflate the payload by ~33% as base64 and can OOM the tab.
- **Pinned base image** — the Dockerfile pins `nginx:1.27-alpine` so rebuilds are reproducible; bump deliberately rather than drifting on `:alpine`.
- **Safe DOM writes** — every user-controlled string (painting title, filename, warnings) flows through `textContent`, never `innerHTML`. There are no DOM-XSS sinks in the app today; CSP is defense-in-depth for the future.

### Customization

To adapt this tool for a different artist:

1. Call `FWSApp.setConfig({ lastName: 'SMITH', firstName: 'jane' })` before use, or update the defaults in `app.js`
2. In `index.html`, update the page title and any hardcoded references
3. In `help.html`, update the filename examples and references to "Carol Gallion"
