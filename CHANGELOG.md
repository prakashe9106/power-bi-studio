# Changelog

All notable changes to Deneb Spec Studio, newest first.

## 2026-07-13

### Added — image-attach ("match this design")
- 📎 attach button next to the prompt box lets you upload a reference image (chart screenshot, mockup, etc.).
- When attached, the image is sent to Gemini alongside your text as a multimodal request; the model is instructed to replicate the image's chart type, layout, and style using only your declared field names.
- You can generate from an image alone (no text required), or combine both, e.g. "like this design but as a line chart".
- Fixed a bug caught during testing: a duplicate `parts` variable name in `callGemini` shadowed the response-parsing code and broke the whole app (blank page). Renamed to `requestParts` / `responseParts`.

### Fixed — Gemini model deprecation (404 on generateContent)
- Root cause: `gemini-2.5-flash` was retired for newer API-key accounts, but Google's `ListModels` endpoint still lists it as if it works.
- Default model changed to `gemini-flash-latest`, a version-agnostic alias that always points at Google's current recommended flash model.
- Added a **Refresh from API** button in Settings that calls `ListModels` with your key and repopulates the model dropdown live; runs automatically whenever Settings opens with a key saved.
- Refresh logic specifically prefers a `-latest` alias over just checking list membership, since the list alone doesn't reveal which entries are actually retired.

### Switched provider — Anthropic → Google Gemini
- Replaced `callClaude` (Anthropic Messages API) with `callGemini` (Google Generative Language API), using the `x-goog-api-key` header and `responseMimeType: "application/json"`.
- Settings modal, error copy, and localStorage key (`deneb_studio_gemini_api_key`) updated accordingly; added a link to `aistudio.google.com/apikey` for getting a free-tier key.
- Reason: the user's Anthropic Console account had no prepaid API credit (separate billing from a Claude Pro subscription), while Gemini's free tier needs no billing setup.

### Added — use the app without any API key
- **Build without AI** panel: pick a chart type (Bar/Line/Area/Scatter/Combo) and map fields to X/Y/Color (plus a second Y and two mark types for Combo); a deterministic JS function assembles a Deneb-correct Vega-Lite spec with no network call.
- JSON tab is now an editable textarea (was read-only) with **Apply edits** / **Format** buttons and inline JSON-parse-error feedback that never clobbers the last valid preview.

### Fixed — local preview tooling
- Port 8080 turned out to be in Windows' reserved/excluded port range; moved the local static file server (`serve.ps1`, `.claude/launch.json`) to port 8090.
- Dropped the unnecessary `-ExecutionPolicy Bypass` flag from `launch.json` — local scripts already run fine under this machine's `RemoteSigned` policy, and the flag tripped a safety classifier.

## 2026-07-13 — initial build
- Single-file, no-build `index.html` app: React + Babel + Vega/Vega-Lite/Vega-Embed loaded from CDN, no Node/Python install required.
- Left panel: editable data-field schema (name/type), chart-type hint chips, generation history.
- Right panel: NL prompt bar, Preview tab (renders the spec against synthetic mock data matching your field types), JSON tab with a Deneb-specific lint checklist (`$schema` present, binds to `dataset`, no fixed width/height).
- System prompt encodes Deneb/Vega-Lite conventions: data source always `{"data":{"name":"dataset"}}`, no top-level `datasets` block, no fixed pixel sizing, scheme-based colors, tooltip encodings, layered combo charts with independent y-scales.
- Settings modal for API key + model, stored only in browser `localStorage`, sent directly to the provider — never through any other server.
- Fixed a Babel-standalone gotcha: the CDN preset's default "automatic" JSX runtime injects `import` statements that don't run in a plain `<script>`; switched to an explicit classic-runtime transform via `Babel.transform` + `eval`.
