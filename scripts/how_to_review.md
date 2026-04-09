# How to Review the DeGIR Dashboard — Step-by-Step Guide

## Prerequisites

- **Browser:** Chromium (preferred over Firefox for better plotly chart rendering performance)
- **Conda env:** `healthtwist_r` (contains all R dependencies)
- **Working directory:** `/scratch/local1/bioinformatics_project/internship/project_2/degir-dashboard`

---

## Step 1: Start the app

```bash
cd /scratch/local1/bioinformatics_project/internship/project_2/degir-dashboard
conda run -n healthtwist_r Rscript -e 'shiny::runApp(".", port = 7878, launch.browser = FALSE)'
```

Open Chromium and navigate to: `http://127.0.0.1:7878`

**Why port 7878?** Any free port works. We use `launch.browser = FALSE` because we're on a remote/headless server — the browser must be opened manually.

**Why `conda run`?** The R packages (shiny, bslib, plotly, etc.) are installed in the `healthtwist_r` conda environment. Running outside this env will produce "there is no package called..." errors.

To stop the app later: press `Ctrl+C` in the terminal.

---

## Step 2: First impression check (~30 seconds)

Just look at the page that loaded. Check:

| What to check | Expected | Why it matters |
|----------------|----------|----------------|
| Page loads without blank screen | Navbar visible, sidebar visible, content area populated | Confirms app.R sourced all modules without error |
| Navbar shows 6 tabs with icons | Überblick, Eingriffe, Komplikationen, Erfolgsraten, Strahlendosen, Über | Confirms bsicons loaded and all `nav_panel()` calls succeeded |
| Sidebar shows 4 filters + reset button | Klinik dropdown, Zeitraum date range, Intervention multi-select, Module checkboxes, "Filter zurücksetzen" button | Confirms `filter_sidebar_ui()` built correctly from data |
| Font looks clean (sans-serif, not Times New Roman) | "Source Sans Pro" from Google Fonts | If you see a serif font, Google Fonts CDN is blocked on your network — cosmetic only, not a bug |

---

## Step 3: Overview tab (Überblick)

This is the landing page. It shows aggregate statistics for whatever data passes the sidebar filters.

### Value boxes (top row)

| Box | Expected value | What it means |
|-----|---------------|---------------|
| Eingriffe | A number like "10.000" (German thousand separator) | Total procedure count in filtered data |
| Kliniken | "19" (with no filters) | Number of distinct clinics. Should be 19 for the full synthetic dataset (15 named + 4-5 reference buckets) |
| Komplikationsrate | A percentage like "5.2%" | Proportion of procedures with any complication |
| Erfolgsrate | A percentage like "85.3%" | Proportion where `Erfolg_computed == "Erfolg"` |

**Why check these?** They're the first thing a user sees. If any shows "–", "NaN%", or a blank, the data loading or type coercion in app.R failed.

### Charts

- **Eingriffe pro Monat (trend line):** X-axis = months in YYYY-MM format, sorted chronologically. Check that months aren't jumbled or repeated. This confirms date parsing worked.
- **Modulverteilung (pie/donut):** Shows modules A–F. Percentages can sum to >100% because one procedure can belong to multiple modules — that's correct, not a bug.
- **Top 15 Interventionen (horizontal bar):** Exactly 15 bars, sorted by frequency. Labels should be readable (not cut off by the left margin). If labels are truncated, the left margin in `plotly_layout()` needs to be wider.

---

## Step 4: Test sidebar filters

This tests the reactive filter chain — the backbone of the entire app.

### 4a. Clinic filter

1. Select "Klinik_03" from the Klinik dropdown.
2. **Expected:** Value boxes update. "Kliniken" should show "1". Procedure count drops significantly.
3. **Why:** Confirms the `filtered` reactive in `utils_filters.R` correctly applies the clinic filter.

### 4b. Date range filter

1. Shrink the date range to just 3 months (e.g., 2024-01 to 2024-03).
2. **Expected:** Trend plot shows only those 3 months. Procedure count drops.
3. **Why:** Confirms date filtering works and charts react to date changes.

### 4c. Intervention filter

1. Select 2 specific interventions from the Intervention multi-select dropdown.
2. **Expected:** Top 15 bar chart now shows only those 2 interventions.
3. **Why:** Confirms the intervention filter interacts correctly with downstream charts.

### 4d. Module filter

1. Check only module "A" in the checkboxes.
2. **Expected:** Data filters to only procedures belonging to module A. Pie chart should still show all modules present in the filtered data (some procedures belong to multiple modules).
3. **Why:** Confirms the `rowSums` module filtering logic works.

### 4e. Reset button

1. Click "Filter zurücksetzen".
2. **Expected:** Clinic goes back to "Alle Kliniken", dates reset to full range, interventions cleared, modules unchecked.
3. **Why:** Confirms the `observeEvent(input$reset, ...)` handler in app.R updates all 4 filter inputs.

---

## Step 5: Edge case — clear a date field

This tests a specific bug fix (C1 from review round 2).

1. Click on the **start date** in the Zeitraum date range picker.
2. Select all the text and delete it (Backspace/Delete), leaving the field empty.
3. **Expected:** The dashboard should still show data (treating the empty start date as "no lower bound"). It should NOT go completely blank.
4. **Why:** Before the fix, comparing `>= NA` in R yields `NA`, which `dplyr::filter()` drops — causing all rows to disappear. The fix uses `is.na(dt_start) | ...` to handle this gracefully.
5. Click "Filter zurücksetzen" to restore.

---

## Step 6: Eingriffe (Interventions) tab

This tab benchmarks one clinic's procedure mix against all others using **proportions** (not absolute counts).

### Clinic selector behavior

1. The local "Eigene Klinik auswählen" dropdown should show "Klinik_01" on first load.
2. Select "Klinik_05" locally. The chart should update.
3. **Now test the global→local sync:** Go to the global sidebar and select "Klinik_10". Come back to Eingriffe — the local selector should now say "Klinik_10".
4. **Now test the non-destructive clear:** Set the global sidebar back to "Alle Kliniken". The local selector should STAY on "Klinik_10" — it should NOT jump back to "Klinik_01".
5. **Why:** This tests the H1 fix from review round 2. The old `observe()` would aggressively overwrite the local selection whenever the global changed. The new `observeEvent(..., ignoreNULL = TRUE)` only pushes changes when a specific clinic is selected.

### Chart hover

1. Hover over a bar in the chart.
2. **Expected:** Tooltip shows something like `"Intervention_X: 14.5%"` with a % sign.
3. **Why:** Tests M1 fix. Before the fix, hover showed "14.5" without the % symbol, which users could confuse with absolute counts.

### DT table localization

1. Scroll down to the detail table.
2. Look at the **pagination controls** at the bottom.
3. **Expected:** German text like "Zeige 1 bis 20 von X Einträgen" and "Nächste"/"Vorherige" buttons.
4. **If you see English** ("Showing 1 to 20 of X entries", "Next"/"Previous"): The CDN URL for German localization failed to load. This could mean no internet access from the server, or the CDN is blocked. Not a code bug, but a deployment concern.
5. **Why:** Tests M2 fix. We replaced partial inline German translations with a full CDN-based `de-DE.json` file.

### CSV download

1. Click "Tabelle als CSV".
2. **Expected:** A CSV file downloads with intervention proportions.
3. **Why:** Confirms `readr::write_csv()` works and the download handler is wired correctly.

---

## Step 7: Komplikationen (Complications) tab

This tab uses the `filtered` reactive (includes clinic filter), not the benchmark reactive.

### Value boxes

| Box | Check for |
|-----|-----------|
| Komplikationsrate | A percentage, not "–" or "NaN%" |
| Major-Komplikationen | A smaller percentage than the total complication rate |
| Dauerschäden | Should be very small (< 1% typically) |
| Eingriffsletalität | Should be near 0% |

**Why:** These directly call `mean(df$ColumnName)` on binary 0/1 columns. If any shows "–", the column might be missing or all-NA.

### Heatmap

1. **Is it colorful?** You should see varying shades of red/white across the grid. If it's all white or all dark red, the dynamic colorscale might not be working.
2. **Hover over cells.** Tooltip should show: "Intervention_X, Grad A: 3.2%, n = 150".
3. **Are columns labeled A through F?** This confirms the `grade_cols` name-to-column mapping in `mod_complications.R` correctly matched the synthetic data's column names.
4. **Why:** The heatmap is the most visually distinctive feature of the dashboard (it doesn't exist in the PDF reports). If it doesn't look right, it undermines the main value proposition.

---

## Step 8: Erfolgsraten (Success Rates) tab

This tab uses the `benchmark` reactive (NO clinic filter) so it can compare one clinic against all others.

### Benchmark plot (top chart)

1. Shows grouped horizontal bars: blue = own clinic, grey = reference.
2. **Key check — are these the most common procedures?** The interventions shown should roughly match the most frequent ones from the Overview tab's Top 15 chart. They should NOT be only interventions with 100% success rates and tiny sample sizes.
3. **Why:** Tests C2 fix from round 2. Before the fix, the chart sorted by success rate and showed the 15 best-performing procedures (selection bias). Now it sorts by case volume (`n`) and takes the 15 most common.

### Stacked plot (second chart)

1. Each bar should visually stack to approximately 100%.
2. Colors: blue (Erfolg) + orange (Teilerfolg) + dark red (Misserfolg).
3. Hover should show percentages.
4. **Why:** If bars don't stack to ~100%, the `calc_rates` function has a bug (shouldn't happen since Erfolg + Teilerfolg + Misserfolg are mutually exclusive factor levels).

---

## Step 9: Strahlendosen (Doses) tab

### Box plots

1. Select dose metric "DFP" (default).
2. Grey box plots should appear for each intervention (all clinics combined).
3. Blue diamond markers should overlay showing your clinic's median.
4. **Key check:** Are these the 15 most common interventions? Change "Min. Fälle" to 1 — more interventions might appear but still capped at 15.
5. **Why:** Same C2 fix as success tab — ensures selection is by volume, not by extreme dose values.

### Metric switching

1. Switch through all 4 metrics: CTDI, DFP, DLP, DLZ.
2. Each should produce a different set of box plots with appropriate axis labels and units.
3. If any metric shows an empty plot, that column might be all-NA in the synthetic data.

---

## Step 10: Über (About) tab

Static content checks:

| What | Expected |
|------|----------|
| DSGVO warning banner | Yellow box at top saying "synthetische Daten" and "Bootstrap-Resampling mit Perturbation" |
| Technology section | Lists R, Shiny, bslib, plotly, DT — does NOT mention "synthpop" |
| GitHub link | Clickable, opens `github.com/thejusmahajan/degir-dashboard` in new tab |
| Icons | Should all be Bootstrap Icons style (simple line icons). No FontAwesome icons (filled/different style) |

**Why "Bootstrap-Resampling" not "synthpop"?** The synthetic data was generated using bootstrap resampling + perturbation, not the synthpop package (which was too slow). Claiming synthpop when we didn't use it would be inaccurate.

---

## Step 11: Mobile responsiveness

1. In Chromium, press `F12` to open DevTools.
2. Click the **device toggle** button (phone/tablet icon, top-left of DevTools panel, or press `Ctrl+Shift+M`).
3. Select a device like "iPhone 12 Pro" from the dropdown.
4. **Check:**
   - Does the sidebar collapse into a toggleable menu?
   - Can you still navigate between tabs?
   - Are value boxes stacked vertically (not overlapping)?
   - Are charts scrollable/zoomable?
5. **Why:** bslib/Bootstrap 5 handles most responsiveness automatically, but plotly charts with fixed heights can overflow on small screens. This is a "nice to have" check — the primary audience uses desktop.

---

## Step 12: Performance check

1. Set filters back to defaults (no filters / "Alle Kliniken").
2. Rapidly click through all 6 tabs: Überblick → Eingriffe → Komplikationen → Erfolgsraten → Strahlendosen → Über.
3. **Expected:** Each tab should render within 2–3 seconds. Loading spinners should appear briefly, then charts render.
4. **If any tab takes >5 seconds:** Note which tab and which chart. This suggests the reactive computation is too heavy and might need pre-computation or caching.
5. **Why:** On shinyapps.io free tier (1 GB RAM, shared CPU), performance will be worse than local. If it's slow locally with 10K rows, it'll be painful in production.

---

## What to write down

For each issue you find, note:

1. **Which tab** (e.g., "Erfolgsraten")
2. **What you did** (e.g., "selected Klinik_03, switched to Erfolgsraten tab")
3. **What you expected** (e.g., "grouped bar chart with Klinik_03 highlighted")
4. **What actually happened** (e.g., "empty plot with 'Keine Daten' message")
5. **Screenshot** (optional but helpful — `Ctrl+Shift+S` in Chromium for area screenshot)

Paste errors and observations into the Gemini 3.1 Pro debugging session. Include the full R console output if the app crashes.

---

## Stopping the app

Press `Ctrl+C` in the terminal where the app is running. If it doesn't stop, press `Ctrl+C` again.

To restart after code changes, just re-run the same command from Step 1. Shiny does NOT hot-reload — you must restart the process to pick up file changes.
