# Rene Herse Tire Pressure Calculator

WordPress plugin providing interactive tire calculators. One codebase, two shortcodes, each
intended for its own page:

| Shortcode | Tabs |
| --- | --- |
| `[tire_pressure_calculator]` | Simple · Pro |
| `[tire_finder]` | Tire Finder · Will It Fit? |

## Project structure

- `tire-pressure-calculator.php` — plugin entry point. Version number lives here, along with
  `RHC_TPC_TAB_LABELS` (slug → visible label) and `RHC_TPC_SHORTCODES` (shortcode → tab list).
- `templates/shell.php` — tab nav + panel wrappers, driven by a `$tabs` array
- `templates/partials/tab-{slug}.html` — one panel body per tab, **plain HTML, no PHP**
- `tire-pressure-calculator/assets/` — CSS and JS, shared by both shortcodes
- `tools/build-static.mjs` — dev-only generator for the standalone preview pages
- `tools/build-catalog.mjs` — regenerates the tire catalog in the JS from the spreadsheet
- `tools/xlsx-read.mjs` — minimal dependency-free .xlsx reader used by the above
- `Tire Catalog.xlsx` — Jan's tire data, the source of truth for the Tire Finder
- `index.html`, `calculator.html`, `finder.html` — **generated**, do not hand-edit
- `composer.json` — declares the Plugin Update Checker dependency
- `.github/workflows/release.yml` — builds the plugin ZIP and publishes the GitHub Release
- `.github/workflows/build-test.yml` — same build, run by hand; the ZIP is a run artifact, no release

## Adding or changing a tab

Panel markup exists in exactly one place — `templates/partials/`. Both the plugin and the
standalone preview pages read those files, so there is nothing to keep in sync by hand.

1. Add/edit `templates/partials/tab-{slug}.html`.
2. Register the slug and its label in `RHC_TPC_TAB_LABELS`, and add it to the right shortcode
   in `RHC_TPC_SHORTCODES`.
3. If the tab has inputs, give it a state prefix in the JS — `TAB_PREFIX`, `TAB_IDS`, `state`,
   and the `onField` wiring in the init block. Tabs with no inputs map to `null`.
4. Run `node tools/build-static.mjs` and commit the regenerated HTML.

The partials are plain HTML precisely so the generator can inline them; keep PHP out of them.
If a partial ever genuinely needs PHP, the generator has to learn to strip it.

The JS must tolerate any tab being absent, since the two shortcodes render different subsets.
Guard shared helpers with null checks; `liveCalc()` is the single gate that stops a calculator
running for a tab that isn't on the page.

## The tire catalog

`Tire Catalog.xlsx` is the source of truth for which tires exist. Jan maintains it; the
`TIRE_CATALOG` array in the JS is **generated from it** and sits between two markers:

```
// ── BEGIN GENERATED CATALOG — do not edit by hand ──
// ── END GENERATED CATALOG ──
```

After Jan sends a new spreadsheet, drop it in as `Tire Catalog.xlsx` and run:

```
node tools/build-catalog.mjs
node tools/build-static.mjs      # the preview pages embed the same JS
```

The generator validates as it reads — unknown tread names, non-numeric or implausible
baselines, bad Y/N values, a tire with no casings, duplicate model+tread within a wheel size.
On any problem it writes nothing and lists what to fix, so a typo in the sheet can't reach the
site silently. Rows with a single populated cell are skipped, which is how Jan's trailing
provenance note survives without tripping it.

The sheet is located by its **headers**, not its tab name — Excel truncates long tab names
to 31 characters and a Save As can rename it, so the first sheet carrying the required
columns wins. Column order doesn't matter either; columns are looked up by name.

Three columns feed the rider-facing name, all verbatim from the sheet:

- **Wheel Size** doubles as the dropdown label, so it appears exactly as typed — `26"`,
  `650B`, `700C / 29"`. `sizePrefix()` takes the part before any ` / ` for tire names, so
  `700C / 29"` becomes `700C x 26 mm Cayuse Pass`. It must be spelled identically on every
  row of a size or the menu gets duplicate entries; the generator warns on near-misses.
- **Nominal Size** is the size in the name: `700C x 32 mm Stampede Pass`.
- **Nominal Size 2** is the parenthetical, printed verbatim, blank meaning none. It is
  fixed per tire on purpose (Jan, 19 Aug): Naches Pass reads `(42 mm)` whether or not the
  rider picked tubeless, even though the tire measures 41–43 depending on casing. The
  measured figure has its own row in the result card.

Pressure is still calculated from the derived width, never from these strings.

Five optional columns (Oct–Dec 2026) — a blank cell means "no limit" / "no link" /
  "no photo" for that tire:

- **Max Pressure TUBES (psi)** and **Max Pressure TUBELESS (psi)** (picked by the rider's
  tube choice) drive `tireFinderPressure()`: over the max → soft pressure;
  over 80% of it (`TF_ENDURANCE_SHARE`) → Endurance casing; still over → no pressure,
  "select a wider tire" message.
  For tubeless on a hookless rim (or "Don't know") the maximum is the lower of that and the ETRTO
  hookless limit for the tire's **printed** width (`HOOKLESS_BANDS`, `tirePrintedWidth()`),
  the same table the Pro calculator uses. Inner tubes lift the hookless limit in both
  calculators — Rene Herse has tested and confirmed it (Jan, 28 Dec 2026).
- **Product Link** makes the tire name a link; **TPU Tube Link** feeds the tube line
  shown to riders on tubes. Tubeless riders get the sealant line, whose link is a
  constant in the JS because it is the same for every tire.
- **Photo Link** is the address of an image, shown at the top of the result card and linked
  to the product page. The generator warns if it doesn't look like an image address.

A tire's measured width is built up in this order:

```
baseline
  + max(0, rim width − design rim) × 0.3     rim field blank ⇒ 23 mm
  × 1.03  if Extralight
  × 1.01  if tubeless
```

The measured width is for display and pressure only. Tires are **chosen** on their baseline or
printed width, whichever is nearer to the request (`tireNearDiff()`), so neither rim width nor
casing can tip a rider into a different tire or tread. The rider's tread wins if a tire with it
is within 3 mm on that measure (`TF_TREAD_TOLERANCE`; Jan, 29 Dec 2026).

## Defaults and wheel size

A blank bike weight means 22 lb (`DEFAULT_BIKE_LB`, all three calculators) and a blank rim
width means 23 mm (`DEFAULT_RIM_MM`). `wheelSizePsi()` lowers pressure 0.5 psi per 3" of
wheel diameter with 700C / 29" as zero, so 26" is +0.5 and 32" is −0.5. It applies to the Pro
tab and the Tire Finder; the Simple tab deliberately doesn't ask for a wheel size. A new
wheel size in the spreadsheet needs a diameter in `WHEEL_DIAMETER_IN`.

## Result-card browsing

The Tire Finder's Go wider / Go narrower buttons walk `state.tf.ladder`, every tire in the
chosen wheel size with the recommended tire's tread, ordered by baseline width. `state.tf.browse` holds the tire the rider
stepped to; it overrides the recommendation until any input changes, which is why the tab's
fields are wired through `onTfField()` rather than `onField()`.
The tread is held while browsing at Jan's request (20 Aug).

## Standalone preview pages

`index.html` (a link hub), `calculator.html`, and `finder.html` are generated by
`node tools/build-static.mjs` and are **not** part of the released plugin — the release
workflow copies an explicit allowlist that excludes the repo root. They exist for local testing
and for sending to Jan and his partners. Regenerate them after any template change.

## Test builds

To install on a test site without releasing: **Actions → Build test package → Run workflow**,
then download the run's artifact, `tire-pressure-calculator-test-<commit>.zip` — that is the
plugin ZIP itself, uploaded to WordPress as it is. Pick the branch in the Run workflow
dropdown: `main` for the next release, `release/1.0` to try a production fix. No tag, no release,
so live sites are never offered it. Artifacts expire after 30 days.

## Branches

| Branch | Holds | Version |
| --- | --- | --- |
| `main` | the next release, under test | `1.1.0-dev` |
| `release/1.0` | what is live, for fixes to production | `1.0.x` |

`release/1.0` was cut from `v1.0.6`. A production fix is made there and released from
there, then merged or cherry-picked into `main` so the next release keeps it.

`main` carries a `-dev` version between releases, for two reasons. The release workflow
refuses it (see below), so a stray tag on `main` publishes nothing. And WordPress ranks
`1.1.0-dev` above every `1.0.x`, so a test site running a dev build is never offered a
production fix as an "update" that would overwrite it; it is offered `1.1.0` when that ships.

Launching `main` means dropping `-dev` (to `1.1.0`), tagging, and pushing the tag; then
bump `main` to the next `-dev` and, if fixes to that release are expected, cut
`release/1.1` from the tag.

## Releasing a new version

**Never build or upload the ZIP manually.** The GitHub Actions workflow handles it — it runs `composer install`, packages the ZIP with the `vendor/` folder included, and attaches it to the release. Skipping this produces a broken plugin that fails to activate.

The correct process, on whichever branch is being released:

1. Update the version number in `tire-pressure-calculator.php` (two places: the header comment and the `RHC_TPC_VERSION` constant).
2. Commit and push the version bump.
3. Tag the commit and push the tag — the workflow fires automatically.

The workflow's first step checks that the tag equals both version strings and is a plain
release number (digits and dots). Anything else fails before a Release is created.

In practice, just say: **"Bump the version on release/1.0 to 1.0.X, tag it, and push the tag to trigger the release workflow."**
