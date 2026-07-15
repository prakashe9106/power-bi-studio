# Power BI Studio — Product & Engineering Handoff

**Purpose of this document:** a self-contained brief for an AI coding assistant (any platform) to continue building this product without needing the original conversation history. It covers the vision, what's built, how it's built (so new code matches existing conventions), and exact specs for what's left.

---

## 1. Product vision

Power BI Studio is an AI-powered, all-in-one development environment for Power BI: data modeling, DAX, Power Query, Deneb (custom Vega/Vega-Lite visuals), documentation, performance analysis, collaboration, and deployment — unified in one browser-based tool. It's organized as 17 modules reachable from a single hub page, grouped into **Build**, **Document & Optimize**, and **Share & Manage**.

Three modules are fully built (Deneb Studio, DAX Studio, Dataset Analyzer); the other 14 are stub pages with a feature list and a "coming soon" placeholder, ready to be built out following the same conventions. Full specs for the remaining ones are in [Section 6](#6-remaining-modules--specs-to-build).

---

## 2. Non-negotiable architectural constraint

**There is no Node.js, no npm, and no build step on the target machine(s), by design — do not introduce one.** Every page is a single static `.html` file that works by double-clicking it or serving it with a trivial static file server. This is a hard constraint discovered early (Node/npm are not installed and cannot be assumed), not a stylistic choice — code that requires `npm install` or a bundler will not run.

Consequences:
- All libraries load from a CDN via `<script src="https://unpkg.com/...">` in the `<head>`. Already in use: `react@18`, `react-dom@18`, `@babel/standalone`, `xlsx@0.18.5` (SheetJS).
- No JSX files, no `.jsx`/`.tsx` extensions, no module bundling. JSX is transpiled **in the browser at page-load time** (pattern below).
- No shared JS modules via `import`/`export` across app pages except the two files under `shared/`, which are loaded via plain `<script src="shared/shell.js">` tags (no ES modules, no bundler).
- New third-party functionality (a new formatting library, a chart library, etc.) must be addable via a single CDN `<script>` tag, or must be hand-written.

---

## 3. File inventory

```
index.html                    AI Workspace hub — module grid, quick actions
deneb-studio.html             Deneb Studio — BUILT (full-screen app, own layout)
dax-studio.html               DAX Studio — BUILT (largest file, ~2100 lines)
dataset-analyzer.html         Dataset Analyzer — BUILT
model-designer.html           stub
visual-builder.html           stub
theme-studio.html             stub
svg-icon-studio.html          stub
dashboard-designer.html       stub
documentation-generator.html  stub
performance-analyzer.html     stub
ai-report-builder.html        stub
ai-assistant.html             stub
template-marketplace.html     stub
team-workspace.html           stub
deployment-center.html        stub
learning-center.html          stub
shared/shell.css              shared dark theme + sidebar CSS (used by every page except deneb-studio.html)
shared/shell.js                sidebar nav renderer + module registry + collapse toggle
pbix-bridge.ps1                 local PowerShell HTTP bridge to a running Power BI Desktop instance
serve.ps1                       trivial static file server (only needed if file:// is blocked)
README.md                       user-facing docs
.claude/launch.json             lets Claude Code's browser preview tool auto-launch serve.ps1
```

---

## 4. Conventions every new page must follow

### 4.1 Page skeleton (stub → built module)

Every built module is one `<!doctype html>` file with this shape:

```html
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Module Name - Power BI Studio</title>
<link rel="stylesheet" href="shared/shell.css" />
<script crossorigin src="https://unpkg.com/react@18/umd/react.production.min.js"></script>
<script crossorigin src="https://unpkg.com/react-dom@18/umd/react-dom.production.min.js"></script>
<script crossorigin src="https://unpkg.com/@babel/standalone/babel.min.js"></script>
<!-- any extra CDN libs the module needs go here -->
<style>
  #root { flex: 1; min-width: 0; height: 100%; display: flex; flex-direction: column; overflow: hidden; }
  /* module-specific styles */
</style>
</head>
<body>
<div class="shell">
  <div class="shell-sidebar" id="shell-sidebar"></div>
  <div id="root"></div>
</div>

<script type="text/plain" id="app-source">
  // ALL React/JSX code goes in here, as *plain text* (not executed by the browser directly)
  const { useState, useEffect, useMemo, useRef } = React;
  function App() { /* ... */ }
  ReactDOM.createRoot(document.getElementById("root")).render(<App />);
</script>
<script src="shared/shell.js"></script>
<script>initShell("module-key");</script>
<script>
(function () {
  var src = document.getElementById("app-source").textContent;
  var out = Babel.transform(src, { presets: [["react", { runtime: "classic" }]] }).code;
  (0, eval)(out);
})();
</script>
</body>
</html>
```

**Why the `<script type="text/plain">` + `Babel.transform` + `eval` dance, instead of `<script type="text/babel">`:** Babel standalone's default "automatic" JSX runtime injects an `import` statement for `react/jsx-runtime`, which fails in a plain `<script>` with no module loader. Forcing `presets: [["react", { runtime: "classic" }]]` avoids that. This was a real bug hit early in development (blank white page) — don't regress it by switching back to `type="text/babel"` or the automatic runtime.

Stub pages (not yet built out) are much simpler — no React, no CDN scripts, just static HTML using `shared/shell.css` classes (`.feature-list`, `.placeholder-card`, `.badge-soon`, `.badge-live`). Look at any current stub (e.g. `model-designer.html`) for the exact shape before building it out.

### 4.2 Design system (`shared/shell.css`)

Dark theme, defined once as CSS variables and reused everywhere (including by pages like `dax-studio.html` that don't rely on `shared/shell.css` for their inner layout but reuse the same variable names in their own `<style>` block for visual consistency):

```css
--bg: #0f1115;        --panel: #171a21;      --panel-2: #1e222b;
--border: #2a2f3a;    --text: #e4e6eb;       --text-dim: #9aa1ad;
--accent: #6ea8fe;     --accent-2: #58c48b;   --danger: #ef6461;   --warn: #e2b93b;
--mono: ui-monospace, SFMono-Regular, Menlo, Consolas, "Liberation Mono", monospace;
--sans: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
```

Common reusable classes already defined in `shared/shell.css` (use these instead of inventing new ones where they fit): `.btn` / `.btn.primary` (small/ghost variants are added locally per page since shell.css only has the base), `.chip` / `.chip.active`, `.feature-list`, `.placeholder-card`, `.badge-soon` / `.badge-live`, `.quick-grid` / `.quick-card`.

Patterns repeated inside built modules (defined locally per-page, not shared, but should be copied verbatim for consistency): `.modal-backdrop` / `.modal` (confirm/settings dialogs), `.lint-item` with `.ok` / `.info` / `.warn` / `.error` variants (colored status rows — used for checklists, diagnostics, warnings everywhere), `.status-line` / `.status-line.error`, `.spinner` (CSS-only spin animation), `.code-editor` / `.code-block` (monospace textareas/preformatted blocks), `.empty-state`.

### 4.3 The shared sidebar (`shared/shell.js`)

`PBI_MODULE_GROUPS` is the single source of truth for the 17-module nav (name, file, icon, group). **When a stub page is built out, no change to `shared/shell.js` is needed** — the entry already exists; only the page's own content changes. Only add/edit entries here if the module list itself changes (new module, renamed module, regrouping).

Every page calls `initShell("module-key")` after `shared/shell.js` loads, which renders the sidebar and marks the current page active. The sidebar also has a collapse/expand toggle (icon-only rail vs. full labels), state persisted in `localStorage["pbi_studio_sidebar_collapsed"]`.

### 4.4 AI integration pattern (Gemini)

Every AI-backed module talks directly to Google's Generative Language API from the browser — no backend. This exact pattern is duplicated (not shared as a module, per the no-bundler constraint) in `deneb-studio.html`, `dax-studio.html`, and `dataset-analyzer.html`; copy it verbatim into any new AI-backed module:

```js
async function callGemini(apiKey, model, systemPrompt, userMessage) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;
  const resp = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json", "x-goog-api-key": apiKey },
    body: JSON.stringify({
      system_instruction: { parts: [{ text: systemPrompt }] },
      contents: [{ role: "user", parts: [{ text: userMessage }] }],
      generationConfig: { temperature: 0.2, maxOutputTokens: 8192, responseMimeType: "application/json" },
    }),
  });
  if (!resp.ok) throw new Error(`API error ${resp.status}: ${(await resp.text()).slice(0, 400)}`);
  const data = await resp.json();
  const cand = data.candidates && data.candidates[0];
  if (!cand) throw new Error("No response from Gemini" + (data.promptFeedback ? `: ${JSON.stringify(data.promptFeedback)}` : ""));
  const text = ((cand.content && cand.content.parts) || []).map(p => p.text || "").join("");
  if (!text) throw new Error(`Gemini returned no text (finishReason: ${cand.finishReason || "unknown"})`);
  return text;
}

function extractJson(text) {
  let t = text.trim();
  const fence = t.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fence) t = fence[1].trim();
  const start = t.indexOf("{"), end = t.lastIndexOf("}");
  if (start >= 0 && end > start) t = t.slice(start, end + 1);
  return JSON.parse(t);
}
```

Rules to keep following:
- **Always** set `generationConfig.responseMimeType: "application/json"` and design every system prompt to say *"Output ONLY a single valid JSON object: {...exact shape...}. No markdown code fences, no text before or after."* — this has proven reliable; free-text responses have not been used anywhere.
- Every system prompt ends with an instruction to never invent table/column/measure names beyond what's given in the schema block.
- `listGeminiModels(apiKey)` (also duplicated per page) hits `GET https://generativelanguage.googleapis.com/v1beta/models` with header `x-goog-api-key` to populate the model dropdown in Settings.

**Shared API key across modules**, via `localStorage`:
- `pbi_studio_gemini_api_key` / `pbi_studio_model` — the current shared keys. New modules should read/write these.
- `deneb_studio_gemini_api_key` / `deneb_studio_model` — legacy keys from when Deneb Studio was the only module; still read as a **fallback only** (`localStorage.getItem("pbi_studio_gemini_api_key") || localStorage.getItem("deneb_studio_gemini_api_key") || ""`) so a key entered before the multi-module key existed still works. Don't write to these legacy keys from new code.

Every built module has an identical `SettingsModal` component (API key input with show/hide, model dropdown, "Refresh from API" button, save/cancel) — copy it from `dax-studio.html` verbatim for any new AI-backed module.

**"Load sample" convention:** every AI-backed module has a canned, hand-written example dataset/measure/spec so the whole UI is explorable with zero API key and zero setup. Always add one for a new module — it's also invaluable for the AI's own testing loop (see §7.3).

### 4.5 Naming & code style

- Plain `var`/`function` in `shared/shell.js` (runs directly, no Babel); `const`/arrow functions/JSX freely inside the `#app-source` blocks (Babel-transpiled).
- No semicolon-free style — use semicolons.
- No comments explaining *what* code does; comments only for non-obvious *why* (a handful of gotchas across the codebase are commented — e.g. the Babel classic-runtime note, the `renderTextFlat` bracket-adjacency rule).
- Functions and components are broad, single-file, not split into multiple files — this is intentional given the no-bundler constraint, not an oversight.

---

## 5. Built modules — what exists today

### 5.1 Deneb Studio (`deneb-studio.html`)

The first module built, predates the multi-module shell — it's a **full-screen standalone app** with its own topbar/layout (not using `shared/shell.css` for its inner UI), but it does include the sidebar (`shared/shell.js`) for cross-module nav, plus a "← Studio" link back to the hub.

Generates Vega-Lite (or full Vega) JSON specs for Deneb, Power BI's custom Vega/Vega-Lite visual, from a natural-language prompt. Field schema (name/type/role) on the left; prompt bar, Preview tab (renders against synthetic mock data matching declared field types via `vega-embed`), and an editable JSON tab with a Deneb-specific lint checklist (checks for `$schema`, `{"data":{"name":"dataset"}}` binding, no fixed pixel sizing). Also has a fully deterministic "Build without AI" panel (dropdowns → spec, no network call) for Bar/Line/Area/Scatter/Combo charts.

### 5.2 DAX Studio (`dax-studio.html`, ~2100 lines — the largest and most feature-complete module)

Schema panel (tables/columns/existing measures) + prompt bar + 8 tabs:

| Tab | What it does | Needs AI? |
|---|---|---|
| **DAX** | Editable generated/hand-written DAX, name field, copy-as-full-definition, download `.dax`, **Format** button | No (Format), Yes (Generate) |
| **Explain** | Line-by-line breakdown (per-line explanation + overall summary + execution flow + assumptions), reusing the deterministic formatter to number lines consistently | Yes |
| **Optimize** | Rewrites DAX for performance (`FILTER(ALL())`→`REMOVEFILTERS`/`KEEPFILTERS`, `SUMMARIZE`→`SUMMARIZECOLUMNS`, `VAR` dedup, `DIVIDE()`, `SWITCH(TRUE())`), with changes list + estimated Low/Medium/High impact | Yes |
| **Fix Error** | Paste a DAX error message → root cause, problem line, corrected DAX, prevention tips | Yes |
| **Checklist** | 0–100 heuristic best-practice score, fully client-side regex/paren-balance checks (no AI, no network) | No |
| **Result** | Live-evaluates the current DAX against a connected Power BI Desktop model via `DEFINE MEASURE ... EVALUATE`, with a "break down by" column picker (mini pivot) and automatic relationship-based warnings for why a breakdown might not filter | Requires bridge, not AI |
| **Dependencies** | Parses `[MeasureName]` references out of every measure (via the DAX tokenizer) into a dependency graph — upstream/downstream chains, circular-reference detection, small hand-rolled SVG diagram, downloadable | No — fully deterministic |
| **Understand** | Bulk AI report (purpose/logic/dependencies/optimization/business meaning/naming) across any number of selected existing measures, plus a client-side exact-duplicate-DAX detector | Yes |

Schema-building UX, all reusable patterns for any future module that needs a table/column/measure picker:
- **+ Add table** — if connected to Power BI Desktop, opens a picker (table dropdown → column checkboxes with All/None) sourced from the live catalog; otherwise falls back to a blank manually-typed table.
- **+ Add column** (per table) — same pattern, scoped to one table's remaining (not-yet-added) columns.
- **+ Add measure** — searchable checklist of the connected model's real measures (with DAX preview snippets), or falls back to a blank measure.
- Checkbox next to any column to mark it "focused" — shown as removable chips above the prompt bar, passed to the AI as "use these fields as the primary columns for this request" (biases generation without hard-restricting the schema sent).

**The DAX formatter** (`formatDax` and its supporting functions: `tokenizeDax`, `parseDaxStructure`, `flattenDaxParts`, `renderDaxExpr`/`renderDaxPart`, `splitDaxTopLevelStatements`) is a hand-written, deterministic (no AI) tokenizer + recursive-descent-ish pretty-printer. It:
- Tokenizes strings, `'quoted identifiers'`, `[bracket identifiers]`, line/block comments, idents, numbers, and operators (careful handling of `&&`/`||`/`<=`/`>=`/`<>` as two-char tokens — an earlier bug had `&&` render as `& &`).
- Splits top-level `VAR .../RETURN` statements (only at paren-depth 0).
- Recursively renders function calls: known DAX functions get uppercased (`DAX_FORMATTER_FUNCTIONS` set); a call inlines if it has ≤1 argument and fits in ~60 chars, otherwise breaks one argument per line with 4-space indent per depth level.
- Is **idempotent** (formatting already-formatted DAX is a no-op) — verified against real production measures fetched live from a connected model.
- Known limitation: multiple trailing line-comments can end up concatenated onto one rendered line (still valid DAX, just not visually separated) — not fixed, documented as an accepted edge case.

This exact formatter is reused by the Explain tab (to get consistent line numbers) and the Fix Error tab (same reason) — **always format DAX before sending it to the AI with per-line numbering**, don't number the raw unformatted text.

### 5.3 Dataset Analyzer (`dataset-analyzer.html`)

Upload `.csv`/`.xlsx` (multi-sheet = multiple tables) or pull real sample rows from a connected Power BI Desktop model. Fully client-side profiling (no AI required for the core feature):
- Hand-written CSV parser (handles quoted fields, embedded commas/newlines, `""` escaping).
- XLSX via SheetJS (`XLSX.read` / `XLSX.utils.sheet_to_json`).
- Per-column type inference (string/number/date/boolean), null %, distinct count, primary-key candidate (≥98% unique, 0% null; when multiple columns qualify, only the one whose name looks like a key/ID gets the visible "PK" tag — an earlier bug showed multiple conflicting PK tags on a table).
- Table role heuristic (fact vs. dimension) from key-like column count + numeric measure column count.
- Cross-table relationship detection: matching key-like column names + ≥80% value overlap between candidate FK and candidate PK.
- Optional **Generate AI insights** (Gemini) for a narrative fact/dimension read + modeling suggestions, layered on top of the deterministic analysis.
- **Send schema to DAX Studio** — the inter-module handoff pattern (see §5.4).
- **Load from Power BI Desktop** — same bridge, but pulls real *rows* (not just schema): for each selected table it runs `EVALUATE ROW("N", COUNTROWS('Table'))` (so the "X of Y rows sampled" message is accurate) then `EVALUATE TOPN(5000, 'Table')`, and feeds the result through the same `analyzeTable()` used for uploaded files.

### 5.4 Inter-module handoff pattern

Dataset Analyzer → DAX Studio is the one example so far: `dataset-analyzer.html` writes `localStorage["pbi_studio_handoff_schema"] = JSON.stringify({tables: [...]})` then navigates to `dax-studio.html?import=schema`. On mount, `dax-studio.html` checks `new URLSearchParams(location.search).get("import") === "schema"`, reads + clears that localStorage key, confirms with the user (`window.confirm`), imports, and calls `history.replaceState` to strip the query param. **Reuse this exact pattern** (localStorage payload key + `?import=xxx` query param + confirm-before-replacing) for any other module-to-module handoff.

---

## 6. Remaining modules — specs to build

All 14 remaining stub pages already have their required-features list (below, verbatim from the original product requirements) embedded in their `<ul class="feature-list">`. Build them the same way DAX Studio / Dataset Analyzer were built: pick the highest-value 2-4 features first, prefer a deterministic/client-side implementation where one is genuinely possible, layer optional AI on top, and always ship a "Load sample" path that needs no API key.

- **Model Designer** — Drag-and-drop relationship canvas; AI-recommended star schema layout; relationship direction and cardinality checks; optimization suggestions for large models. *(Natural follow-on to Dataset Analyzer's relationship detection — could reuse/extend that heuristic and visualize it, similar in spirit to DAX Studio's Dependencies tab's SVG diagram.)*
- **Visual Builder** — AI-recommended visual type per data shape; auto-configured fields/formatting wells; formatting presets; one-click alternate visual suggestions.
- **Theme Studio** — Color palette and typography editor; live preview against sample visuals; accessibility contrast checks; export as a Power BI `theme.json` file.
- **SVG & Icon Studio** — Prompt-to-SVG icon generation; status/KPI indicator sets; consistent stroke-weight and sizing across a set; export ready for Power BI image/icon bindings.
- **Dashboard Designer** — Drag-and-drop layout canvas; responsive dashboard templates; AI layout suggestions based on your visuals; grid and spacing guides.
- **Documentation Generator** — Functional specifications; technical design documents; data dictionary; measure catalog; relationship documentation; end-user guides. *(Natural consumer of DAX Studio's schema/measures and Dataset Analyzer's profiling output.)*
- **Performance Analyzer** — Slow DAX query detection; unused objects report; relationship issue flags; high-cardinality column warnings; ranked optimization opportunities. *(Overlaps with DAX Studio's Checklist/Optimize — consider whether this should be a model-wide rollup of those per-measure checks rather than a separate engine.)*
- **AI Report Builder** — Upload a dataset, get a full starter model; auto-generated measures; auto-generated dashboards; auto-generated documentation. *(This is explicitly an orchestrator across Dataset Analyzer → Model Designer → DAX Studio → Dashboard Designer — build those first.)*
- **AI Assistant** — DAX and Power Query (M) help; SQL help; Deneb/Vega-Lite help; modeling guidance; troubleshooting and error explanations. *(A general-purpose chat wrapper around the same `callGemini` pattern, likely with awareness of the current schema like DAX Studio's prompt does.)*
- **Template Marketplace** — Reusable dashboard templates; shared themes; Deneb chart templates; DAX pattern libraries; icon packs; industry accelerators.
- **Team Workspace** — Project sharing; inline review comments; version history; approval workflows; team collaboration feed. *(No backend exists — this one likely needs a real design decision about persistence, since `localStorage` alone won't support multi-user sharing. Flag this to the user before building rather than assuming a scope.)*
- **Deployment Center** — Development/Test/UAT/Production stages; one-click promotion between stages; deployment history and rollback; release notes per deployment. *(Also likely needs a real target — probably the Power BI REST API / XMLA endpoint for actual deployment, which needs Azure AD auth; clarify scope before building rather than assuming.)*
- **Learning Center** — Interactive tutorials; worked examples; best-practice guides; searchable reference library. *(Content-heavy, low technical risk — a good one to build without much upfront design discussion.)*

---

## 7. The Power BI Desktop live-connection bridge (`pbix-bridge.ps1`)

This is the mechanism that makes "connect to my real, currently-open Power BI file" possible from a pure static-HTML app (browsers cannot open the connection Power BI Desktop needs directly).

### 7.1 How it works

Each open `.pbix` file runs its own local Analysis Services (Tabular/VertiPaq) engine as a child `msmdsrv.exe` process of the `PBIDesktop.exe` window that opened it. The bridge:
1. Enumerates `PBIDesktop.exe` processes (`Get-Process -Name PBIDesktop`) to get window titles (used as human-readable report names, minus the `" - Power BI Desktop"` suffix).
2. Enumerates `msmdsrv.exe` processes (`Get-CimInstance Win32_Process -Filter "Name='msmdsrv.exe'"`), matches each one's `ParentProcessId` to a live `PBIDesktop.exe`, and reads its `-s "<data dir>"` command-line argument.
3. Reads `msmdsrv.port.txt` (UTF-16 encoded) from that data directory to get the engine's TCP port.
4. Connects via `Microsoft.PowerBI.AdomdClient.dll` — the ADOMD.NET client library that ships **inside the Power BI Desktop install itself** (`C:\Program Files\Microsoft Power BI Desktop\bin\`), loaded via `[System.Reflection.Assembly]::LoadFrom(...)` — **not** `Add-Type -Path`, which triggers a `ReflectionTypeLoadException` on this specific assembly (a real issue hit during development; `LoadFrom` + direct type instantiation works fine).
5. Runs DMV queries (`SELECT * FROM $SYSTEM.TMSCHEMA_TABLES` etc.) and/or arbitrary `EVALUATE` DAX queries, and returns JSON over a plain `System.Net.HttpListener` on `http://localhost:51120/`.

### 7.2 Endpoints

- `GET /reports` → `[{ id: <PBIDesktop PID>, title: <window title>, port: <engine port> }, ...]` — one entry per currently-open `.pbix`.
- `GET /schema?id=<PID>` → `{ tables: [{name, columns: [{name, type}]}], measures: [{name, dax}], relationships: [{fromTable, toTable, isActive}] }`. Hidden tables/columns are excluded from `tables`, but relationship endpoints keep hidden table names (needed for graph traversal through auto-generated date tables). Data type mapping is via the Tabular Object Model `DataType` enum (`2`=string, `6`/`8`/`10`=number, `9`=date, `11`=boolean).
- `POST /evaluate` with body `{ id, dax, maxRows? }` → `{ columns: [...], rows: [{...}, ...], truncated: bool }`. Runs the given DAX text (typically `DEFINE MEASURE ... EVALUATE ...` for a scoped, non-persisted measure preview) via `AdomdCommand.ExecuteReader()`. `maxRows` defaults to 500 (Result tab pivot use case); Dataset Analyzer passes a higher cap (5000) for its row-sampling use case. **This is read-only by construction** — DAX's query surface (`EVALUATE`) has no write capability, so no additional guardrails were needed for safety.
  - `DateTime` values are converted to ISO 8601 strings (`yyyy-MM-ddTHH:mm:ss`) before JSON serialization — PowerShell's default `ConvertTo-Json` emits the legacy `/Date(ms)/` wire format otherwise, which is a real bug that was caught and fixed (dates were unreadable/unparseable client-side before the fix).
- CORS: `Access-Control-Allow-Origin: *`, plus `OPTIONS` preflight handling (needed once `/evaluate` started using `POST` with a JSON content-type body, which triggers a browser preflight that `GET`-only endpoints never needed).

### 7.3 Client-side conventions when talking to the bridge

- `PBIX_BRIDGE_URL = "http://localhost:51120"` constant, duplicated per page that needs it (same no-shared-module constraint as everything else).
- A `usePbixReports(active)` custom hook (fetches `/reports`, exposes `{reports, error, retry}`) is duplicated across `dax-studio.html`'s multiple pickers — reuse this pattern for any new module that needs the "which .pbix do you want" picker.
- Every "connect" UI flow shows: a spinner while fetching, a specific error message with the exact fix (`Can't reach the local bridge (...). Start it once with: powershell -File pbix-bridge.ps1 (in the Power BI Studio folder), then click Retry.`), and a `Retry` button. Copy this UX verbatim — it was iterated on for clarity.
- Table names are always DAX-quoted with single quotes when building `EVALUATE`/`DEFINE MEASURE` query text (`daxQuoteTable(name)` → `'${name.replace(/'/g, "''")}'`), regardless of whether the name needs it, for simplicity/safety.

### 7.4 Known operational gotcha (not a bug, a deployment characteristic)

The bridge is a foreground PowerShell process the user must start manually (`powershell -File pbix-bridge.ps1`) and leave running. If it's not running, every "Load from Power BI Desktop" flow degrades gracefully to the error+retry UI above — nothing else breaks. If you (the AI) are testing bridge-dependent features yourself, remember it does **not** survive an unrelated process/session restart and needs to be relaunched.

---

## 8. Testing notes for whoever (human or AI) continues this

- **`location.reload()`, not `navigate()`, when testing via browser automation against the *same* URL.** A same-URL "navigate" call was observed to sometimes no-op rather than truly reloading, which silently carries over stale JS state between test steps and produces very confusing results (state that appears to "change itself"). This cost significant debugging time before being identified — always force a hard reload between test scenarios that must start from a clean slate.
- The bridge is single-threaded (`HttpListener` in a `while` loop, one request at a time) — rapid-fire test requests queue up and can make individual calls appear to take several seconds. This is fine for real usage (a human clicking through at normal pace) but worth knowing if automating tests against it.
- React 18's `createRoot` batches state updates; reading the DOM back **in the same synchronous script** as the click that triggered a state change can read stale values. Split "act" and "assert" into separate calls/turns when testing.
- There is no automated test suite (no Node, no test runner) — verification throughout has been manual/scripted browser interaction (Playwright-style automation) plus direct `curl`/PowerShell calls against the bridge to validate against real data. Continue that approach: verify new features against the real, currently-open Power BI Desktop file where possible, not just synthetic samples.

---

## 9. Quick-start checklist for building the next module

1. Open the target stub page (e.g. `model-designer.html`) — its feature list is already there.
2. Copy the page skeleton from §4.1, reusing `shared/shell.css` + `shared/shell.js` + `initShell("<module-key>")` (key already matches the sidebar entry — don't change it).
3. Decide, per feature: deterministic/client-side, or AI-backed via `callGemini`+`extractJson`, or dependent on `pbix-bridge.ps1`. Prefer deterministic where genuinely possible (matches this codebase's established taste — see the Checklist, Dependencies, and Formatter features, none of which need AI).
4. If AI-backed: write a system prompt that outputs one strict JSON shape, following §4.4's rules exactly.
5. Add a **Load sample** path with hand-written canned data so the module works with zero setup.
6. Reuse existing CSS classes and component patterns (§4.2) rather than inventing new visual language.
7. Verify in-browser (real interaction, not just "it compiles") before considering it done, including a real Gemini call if AI-backed and a real bridge connection if PBIX-backed.
8. Update the built module's `<title>`/content, and update `README.md`'s module list and Files section to move it from "stub" to "built out."
