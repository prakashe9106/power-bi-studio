# Power BI Studio

An AI-powered, no-install development environment for Power BI: data modeling, DAX, Power Query, Deneb, documentation, performance analysis, collaboration, and deployment, unified in one place. See `Power_BI_Studio_Product_Vision_Requirements.docx` for the full product vision.

**Continuing development with a different AI tool?** Read [`AI_HANDOFF.md`](AI_HANDOFF.md) first — it's a self-contained engineering brief covering the architecture, conventions, exact code patterns to reuse, what's built vs. stub, and specs for the remaining 14 modules.

The whole thing is plain HTML/CSS/JS — no Node, no build step, no framework install. Every page loads React/Babel (where needed) straight from a CDN, same approach as the original Deneb Studio module below.

## Structure

- `index.html` — **AI Workspace**, the hub page with a quick-action grid linking to every module.
- `deneb-studio.html` — **Deneb Studio** (see below), built out.
- `dax-studio.html` — **DAX Studio** (see below), built out.
- `dataset-analyzer.html` — **Dataset Analyzer** (see below), built out.
- `model-designer.html`, `visual-builder.html`, `theme-studio.html`, `svg-icon-studio.html`, `dashboard-designer.html`, `documentation-generator.html`, `performance-analyzer.html`, `ai-report-builder.html`, `ai-assistant.html`, `template-marketplace.html`, `team-workspace.html`, `deployment-center.html`, `learning-center.html` — stub pages for the remaining modules from the product vision, each with a feature list and a "coming soon" placeholder.
- `shared/shell.css`, `shared/shell.js` — the common dark theme, sidebar navigation, and page-shell layout used by every page except `deneb-studio.html` (which keeps its own self-contained full-screen layout to avoid disturbing a working app; it links back to the hub instead, and also uses the sidebar shell for navigation on the outside). The **«/»** button at the top of the sidebar collapses it to an icon-only rail (hover an icon for its name) — the state is remembered across pages and reloads via `localStorage`.

## Deneb Studio

A single-file, no-install web app that generates [Vega-Lite](https://vega.github.io/vega-lite/) JSON specs for [Deneb](https://deneb-viz.github.io/) (the custom Vega/Vega-Lite visual for Power BI).

Describe a chart in plain English, and it calls the Google Gemini API to produce a Vega-Lite spec that follows Deneb's conventions (bound to a `dataset` data source, auto-sized, theme-friendly colors), previews it against mock data matching your field schema, and lets you copy/download the JSON to paste into Deneb.

You don't need the AI step at all: the **Build without AI** panel generates common chart types (Bar/Line/Area/Scatter/Combo) deterministically from field dropdowns, and the **JSON** tab is directly editable if you'd rather hand-write or tweak a spec.

## Dataset Analyzer

Drag-and-drop (or click to browse) `.csv` and `.xlsx` files — multi-sheet workbooks become one table per sheet. Everything runs client-side (parsing via a built-in CSV parser and [SheetJS](https://sheetjs.com/) from a CDN for Excel) — no file ever leaves the browser.

**📊 Load from Power BI Desktop** pulls real rows — not just schema — from a `.pbix` file you currently have open, using the same local bridge as DAX Studio's live features. Pick which table(s) to import from a checklist, and for each one it runs a `COUNTROWS` query (so it knows and reports the true table size) plus a `TOPN(5,000, ...)` sample, then profiles that sample exactly like an uploaded file. Read-only, same as everywhere else the bridge is used — see "Load from Power BI Desktop (live)" below for the one-time setup.

For each table it infers column types (string/number/date/boolean), null %, distinct count, and a primary-key candidate, then classifies the table as a likely **fact** or **dimension** table using simple heuristics (numeric measure columns, key-like column names, presence of a clean unique key). Across tables, it detects candidate relationships by matching key-like column names with high value overlap, and surfaces data-quality notes (duplicate rows, high null %, values that look numeric/date but don't parse cleanly, key-like columns that turn out not to be unique).

Click **Generate AI insights** for a Gemini-written narrative read on the same profile — a star-schema judgment call, which tables it thinks are fact vs dimension, and concrete modeling/data-quality suggestions. This is optional; everything else on the page works without an API key.

**Send schema to DAX Studio** hands off the detected tables/columns (types included) to DAX Studio in one click, so you can go straight from "here's my data" to writing measures against it.

## DAX Studio

Define your model's tables/columns and existing measures on the left, describe a measure/calculated column/calculated table in plain English, and it calls Gemini to generate DAX following common best practices (DIVIDE over `/`, CALCULATE filter args over FILTER-wrapping a whole table, VAR for repeated subexpressions, SWITCH(TRUE(), ...) over deep nested IFs).

Check the box next to any column(s) to focus generation on them — they show up as "Focused on" chips above the prompt box, and get passed to the AI as the primary fields to use for that request, instead of leaving it to guess across your whole schema. Useful once you're connected to a real model with a lot of tables.

- **DAX** tab — the generated (or hand-edited) code, with an editable name field, copy-as-full-definition, and download as `.dax`.
- **Explain** tab — asks Gemini to explain the current DAX in plain English; useful for pasting in DAX you didn't write.
- **Optimize** tab — asks Gemini to rewrite the current DAX for performance/readability (including `FILTER(ALL(...))` → `REMOVEFILTERS`/`KEEPFILTERS`, and old-style `SUMMARIZE` with extension columns → `SUMMARIZECOLUMNS`), with a bullet list of what changed, an estimated Low/Medium/High performance impact, and one click to apply it back to the DAX tab.
- **Fix Error** tab — paste the exact error message Power BI gave you for the current DAX, and Gemini diagnoses the root cause in plain language, flags the likely problem line, and generates a corrected expression you can apply with one click, plus prevention tips. Recognizes the common DAX error families: ambiguous scalar context, multi-value-to-scalar, circular dependency, syntax errors, relationship issues, and row/filter context transition problems.
- **Checklist** tab — a deterministic, client-side heuristic linter (no AI, no network) that flags common anti-patterns (unbalanced parens, `/` instead of `DIVIDE()`, `FILTER(Table, Table[Col]=x)` instead of a direct CALCULATE filter, `FILTER(ALL(...))`, old-style `SUMMARIZE` with extension columns, iterators over `ALL(...)`, deeply nested IFs, repeated subexpressions) and rolls them into a 0–100 score. It's explicitly not measuring against your real model or the VertiPaq engine — treat it as a starting point.
- **Result** tab — evaluates the current DAX against your real, connected Power BI Desktop model and shows actual values, with an interactive "break down by" column picker to pivot the result. See below.
- **Dependencies** tab — parses `[MeasureName]` references out of every measure in your schema (entirely client-side, no AI) to build a dependency graph: search any measure to see its full upstream ("depends on") and downstream ("used by" — i.e. what breaks if you change it) chains, with circular references flagged automatically, plus a small SVG diagram of the measure's direct neighbors that you can download.
- **Understand** tab — select any number of your existing measures and Gemini writes a per-measure report (purpose, logic, dependencies, optimization suggestions, plain-language business meaning, and a naming suggestion you can apply in one click). A duplicate-DAX detector runs automatically (no AI) and flags measures that are byte-for-byte identical, so you can consolidate them.
- **Format** — the DAX tab's **Format** button, the per-measure ⚙ icon, and **Format all** run a deterministic (no AI, no network) formatter: uppercases DAX keywords, breaks multi-argument calls onto indented lines, keeps short calls inline, and is idempotent (formatting already-formatted DAX is a no-op).

It shares its Gemini API key/model with Deneb Studio (`pbi_studio_gemini_api_key` in localStorage, falling back to Deneb Studio's existing key on first use) so you only need to enter it once across modules. The Checklist, Dependencies, and Format features never call the network — everything else on this list needs your Gemini key.

### Load from Power BI Desktop (live)

The **📊 Load from Power BI Desktop** button in DAX Studio's topbar pulls real tables and columns straight from a `.pbix` file you currently have open in Power BI Desktop — no export, no manual typing. It does *not* bulk-load measures (a real model can easily have 80+); instead, **+ Add table** and **+ Add column** let you check off just the columns you want, and **+ Add measure** opens a searchable checklist of the model's real measures (with their actual DAX) so you only bring in the ones relevant to what you're doing.

It works by connecting to the local Analysis Services (Tabular) engine that Power BI Desktop spins up for each open file — the same mechanism the real DAX Studio/Tabular Editor use — via `Microsoft.PowerBI.AdomdClient.dll`, which ships inside your Power BI Desktop install (no separate download). A small local bridge script does this connection and serves the result as JSON on `localhost` for the browser page to fetch (browsers can't open that kind of connection directly).

**One-time per session:** start the bridge before clicking the button:

```powershell
powershell -File pbix-bridge.ps1
```

Leave that window open while you use DAX Studio or Dataset Analyzer — both share the same bridge and the same `localhost:51120` port. It binds to `localhost` only, so nothing leaves your machine. Schema browsing (tables/columns/measure DAX) is read-only; the **Result** tab and Dataset Analyzer's PBIX import additionally run read-only `EVALUATE` queries against your model to preview aggregated values or sample rows — DAX's query language can't write back to the model or the `.pbix` file. If it can't find your Power BI Desktop install, edit the `$AdomdDllCandidates` path list at the top of `pbix-bridge.ps1`.

If multiple `.pbix` files are open, the modal lists all of them by window title so you can pick the right one.

### Result tab — preview a measure's actual values

Once you've generated (or hand-written) a measure and you're connected to Power BI Desktop, the **Result** tab evaluates it against your real model without saving anything to the `.pbix` — it uses DAX's `DEFINE MEASURE ... EVALUATE` to scope the measure to just that query. Pick a **Home table** (where the measure would live), hit **Run**, and it shows the measure's actual value. Add columns under **Break down by** to turn it into a mini pivot — each column you add re-groups the result by that dimension, so you can explore how the number splits by region, year, category, etc. Results are capped at 500 rows.

**If a breakdown column shows the same value on every row**, that's not a bug in the query — it means the column can't actually filter the measure. The tool flags this proactively using your model's real relationship metadata (fetched from `TMSCHEMA_RELATIONSHIPS`):

- Columns from a table with **no active relationship** path back to the table(s) your measure references are marked `(no active relationship)` in the "+ Add column" dropdown, and get a ⚠ warning once added — this is genuinely common in finance/date-heavy models with multiple date tables, disconnected lookup tables, or relationships marked inactive in favor of a different one.
- Separately, if the measure's own DAX uses `ALL(...)`, `ALLEXCEPT(...)`, `REMOVEFILTERS(...)`, or `TREATAS(...)`, an ℹ note calls that out too — these can make a measure intentionally ignore ambient filters (e.g. parameter-driven "current year" measures), which looks identical to a missing relationship but is a deliberate design choice in the DAX itself.

## Running it

No build step, no Node, no install. Just open `index.html` in a browser:

- Double-click `index.html`, **or**
- Right-click → Open with → your browser

Then use the sidebar (or the quick-action grid on the home page) to get to any module. Deneb Studio and any future AI-backed module load React/Babel/Vega from CDNs, so those pages need an internet connection; the hub and stub pages don't.

If your browser blocks `fetch()` calls from a `file://` page (rare, but happens under some security policies), serve the folder locally instead:

```powershell
powershell -File serve.ps1
```

then open `http://localhost:8090/`.

## Deneb Studio — using it with AI (Gemini)

1. Click **Settings** and paste your Gemini API key (get a free one at [aistudio.google.com/apikey](https://aistudio.google.com/apikey) — no billing setup required for the free tier). It's stored only in this browser's `localStorage` and sent directly to Google's Generative Language API — never anywhere else.
2. In **Data fields**, list the Power BI columns/measures you'll bind in Deneb (name + type). These are the only field names the model is allowed to use.
3. Optionally pick a **chart type hint** (Bar, Line, Area, Scatter, Combo).
4. Describe the chart, e.g. *"Bar chart of SalesAmount by Region, colored by Category, sorted descending, with a subtitle showing total sales"*, and click **Generate**.
5. Check the **Preview** tab (rendered against synthetic sample data) and the **JSON** tab (includes a lint checklist for Deneb-specific requirements).
6. Keep typing follow-up instructions (e.g. *"make it a dual-axis combo with a line for target"*) and click **Update spec** to iterate — it sends your current spec back to the model for editing.
7. **Copy** or **Download** the JSON, then paste it into Deneb's spec editor in Power BI. Bind the same field names you listed in step 2 to your visual.

Note: on Google's free tier, prompts and outputs may be used to improve their products, unlike a paid API tier. Don't send sensitive data through it.

## Deneb Studio — using it without AI

1. In **Data fields**, list your fields as above.
2. Under **Build without AI**, pick a chart type and map fields to X / Y / Color (and a second Y + two mark types for Combo), then click **Build spec (no AI)**.
3. Or switch to the **JSON** tab, hand-write/paste a spec directly into the editor, and click **Apply edits** (Ctrl/Cmd+Enter) to push it to the preview and lint checklist.

## Notes on the generated specs

- Data is always referenced as `{"data": {"name": "dataset"}}` — this is Deneb's fixed name for whatever table/fields you bind in Power BI, regardless of your actual table name.
- Width/height are left unset so Deneb can size the chart to the report tile.
- Colors default to Vega color `scheme`s rather than hardcoded hex so charts stay legible across Power BI report themes.
- The **JSON** tab's checklist flags common issues (missing `$schema`, missing `dataset` binding, fixed pixel sizing) before you paste into Deneb.

## Hosting & deployment

This app is pure static HTML/CSS/JS, so hosting it is just "put the files somewhere that serves static content." It's currently deployed to GitHub Pages.

- **Repo:** https://github.com/prakashe9106/power-bi-studio
- **Live site:** https://prakashe9106.github.io/power-bi-studio/
- **Branch:** `main`, published via GitHub Pages → Settings → Pages → Source: Deploy from branch → `main` / `(root)`.

### What hosting does and doesn't change

Hosting makes every AI-only feature (Deneb Studio, Dataset Analyzer's file-upload path, and most of DAX Studio — Generate/Explain/Optimize/Fix Error/Format/Checklist/Dependencies/Understand) usable from any device, anywhere: no local server, no `file://`, no install.

It does **not** change anything about the "Load from Power BI Desktop" live-connection features (DAX Studio's Result tab and **+ Add table/column/measure** pickers, Dataset Analyzer's PBIX import). Those talk to `pbix-bridge.ps1` on `localhost:51120`, which only exists on whatever machine is running Power BI Desktop — true whether you open the app via `file://`, a local server, or a hosted URL. Those features only work when you're on that machine with the bridge running; everywhere else they show the same "can't reach the local bridge" message with setup instructions.

### One-time setup (already done for this deployment; here's how to repeat it elsewhere)

1. `git init`, then set a commit identity if none is configured globally: `git config user.name "..."` / `git config user.email "..."`.
2. Create an empty **public** repo on GitHub (`github.com/new`) — don't initialize it with a README/gitignore/license, since the files already exist locally.
3. `git remote add origin https://github.com/<user>/<repo>.git`
4. Add an empty **`.nojekyll`** file at the repo root. GitHub Pages runs Jekyll processing by default, which can interfere with a plain static site that doesn't use Jekyll templating — `.nojekyll` disables it.
5. `git add -A && git commit -m "..."`, then `git push -u origin main`. The push authenticates via **Git Credential Manager** (bundled with Git for Windows), which pops up a normal browser-based GitHub login — no `gh` CLI, personal access token, or SSH key needed.
6. In the repo's **Settings → Pages**, set **Source: Deploy from a branch**, **Branch: `main` / `(root)`**, **Save**. GitHub builds and publishes automatically (30–60 seconds), and redeploys the same way on every future push to `main`.

### Publishing future changes

```powershell
git add -A
git commit -m "describe the change"
git push
```

GitHub Pages redeploys automatically within about a minute — no other steps.

### Why every link is a relative path

Every link/asset reference in the app is relative (`href="dax-studio.html"`, `href="shared/shell.css"`, etc.), never root-relative (`/shared/...`). This is required for GitHub Pages project sites, which serve from a subpath (`https://<user>.github.io/<repo>/`) rather than the domain root — preserve this convention if the repo is ever renamed or moved to a different static host.

## Files

- `index.html` — AI Workspace hub (nav shell + quick actions), plain JS, no CDN dependency.
- `deneb-studio.html` — the fully-built Deneb Studio app (UI, prompt templates, Gemini API call, template builder, mock-data preview).
- `dax-studio.html` — the fully-built DAX Studio app (schema editor, Gemini generate/explain/optimize calls, client-side lint/scoring).
- `dataset-analyzer.html` — the fully-built Dataset Analyzer app (CSV/XLSX parsing, type inference, fact/dimension + relationship + data-quality heuristics, optional Gemini insights).
- `model-designer.html`, `visual-builder.html`, `theme-studio.html`, `svg-icon-studio.html`, `dashboard-designer.html`, `documentation-generator.html`, `performance-analyzer.html`, `ai-report-builder.html`, `ai-assistant.html`, `template-marketplace.html`, `team-workspace.html`, `deployment-center.html`, `learning-center.html` — stub pages for the other 13 modules.
- `shared/shell.css`, `shared/shell.js` — shared theme, sidebar nav, and page layout used by every page except `deneb-studio.html`.
- `pbix-bridge.ps1` — optional local bridge that lets DAX Studio and Dataset Analyzer pull real schema, measures, and row data from a `.pbix` file currently open in Power BI Desktop. See "Load from Power BI Desktop (live)" and "Result tab" above.
- `serve.ps1` — optional local static file server, only needed if `file://` doesn't work for you.
- `.claude/launch.json` — lets Claude Code's browser preview tool launch `serve.ps1` automatically.
