# DeGIR Quality Registry Explorer

An interactive R Shiny dashboard for exploring quality-registry data from **DeGIR**
(*Deutsche Gesellschaft für Interventionelle Radiologie und minimal-invasive Therapie*,
in der Deutschen Röntgengesellschaft e.V.) — the German national quality registry
for interventional radiology.

**Live app:** https://thejusmahajan.shinyapps.io/degir-dashboard/
*(free shinyapps.io tier — the container sleeps when idle and takes ~20 s to wake on the first request)*

Bilingual **German / English**, with a language toggle that switches every label, axis title and
table header at runtime.

---

## Data provenance — read this first

**No real patient data is in this repository.** The app ships with a single 10,000-row file,
`data/synthetic_rawdata.rds`, and the real registry extract it was derived from never left the
secure environment it lived in.

It is worth being precise about what that file is, because in a clinical context the distinction
carries weight and the word "synthetic" is often used loosely:

> `data/synthetic_rawdata.rds` is **not** model-generated synthetic data (as produced by, say,
> `synthpop`'s CART engine). It is a **pseudonymised, resampled and perturbed sample** of the real
> extract. Categorical clinical fields are real values drawn from real records; the privacy
> protection comes from removing identifiers and from disclosure control applied on top.

`scripts/generate_synthetic_data.R` is the one-time script that produced it, and it documents the
method exactly:

| step | what it does |
|---|---|
| **Column selection** | Keeps 30 analysis columns (32 are requested; two are absent from the extract). Every direct identifier is dropped at this point — the file contains no names, no patient or case IDs, no dates of birth, no insurance numbers, no addresses and no free-text fields. |
| **Clinic pseudonymisation** | Real clinic identifiers are replaced with `Klinik_01` … `Klinik_15` and `Klinik_Ref_A` … `Klinik_Ref_E`, the latter collapsing many sites into five buckets. The mapping is not saved and is not reconstructible from this repository. The script intends the numbered labels to be the fifteen highest-volume sites; in the shipped file they are not — see *A bug in this script* below. |
| **Bootstrap resampling** | 10,000 rows drawn with replacement, so row counts and per-clinic volumes no longer correspond to the real ones. |
| **Numeric perturbation** | Radiation dose columns (`CTDI`, `DFP`, `DLP`, `DLZ`) get Gaussian noise at 15 % of each column's standard deviation, clipped at zero. |
| **Date jitter** | Treatment dates are shifted by a random −30 to +30 days, and the treatment-month column is recomputed from the shifted date. |
| **Categorical shuffling** | 15 % of body-region values and 10 % of sex values are permuted among themselves, to break record-level linkage. |

### Residual limitations, stated plainly

- Because resampling copies rows rather than generating new ones, the **combinations** of
  intervention, complication and outcome within a row are real combinations, even though the row
  cannot be tied to a person. There is no age field and no exact clinic, so re-identifying an
  individual patient from this file is not realistically possible — but this is disclosure-controlled
  real data, not fabricated data, and it should be described that way.
- Per-clinic rates shown in the app are **approximate and perturbed**. They are adequate to
  demonstrate the interface; they are not valid for any statement about any real clinic, and
  nothing in this app should be read as a quality judgement about a real site.
- The pseudonymous clinic labels carry no recoverable meaning — see the bug below. Nineteen labels
  appear in the shipped file, and the numbered ones hold between 2 and 63 rows each while the five
  `Klinik_Ref_*` buckets hold about 95 % of the data. Per-clinic panels for the numbered labels are
  therefore drawn on very small samples, and are there to exercise the interface, not to say
  anything.

### A bug in this script

While preparing this README the shipped data was loaded and checked against what the script claims
to do. It does not match. The five `Klinik_Ref_*` buckets hold 95 % of the rows, `Klinik_01` — which
should be the largest site — holds 21, and `Klinik_02` is absent altogether.

The cause is this line, as originally written:

```r
df$customer_number <- full_map[df$customer_number]
```

`full_map` is a named character vector, and `customer_number` arrives as a factor. Indexing a named
vector with a factor makes R use the factor's **integer level codes**, not its labels — so clinics
are relabelled in alphabetical order of their identifier rather than by volume. Reproduced on a toy
registry, the 500-row clinic is labelled `Klinik_05` and a 3-row clinic becomes `Klinik_01`.

The fix is `as.character()`, and the line now reads:

```r
df$customer_number <- full_map[as.character(df$customer_number)]
```

The shipped `data/synthetic_rawdata.rds` was generated before this was found and still carries the
scrambled mapping. It has not been regenerated, because doing so requires the real extract, which is
not available here.

**This bug does not weaken the privacy properties — it strengthens them.** Every site outside the
numbered set is still collapsed into a bucket, every clinic identifier is still pseudonymous, and
the numbered labels now correspond to an alphabetical accident rather than to a volume ranking, so
they leak less than intended, not more. What it does affect is the demo: per-clinic views on the
numbered labels are built on a handful of rows.

It is left documented rather than quietly corrected because it is the third silent, non-crashing
defect found in this body of work, and the pattern is the point: it raised no error, produced
plausible-looking output, and was only caught by checking the result against what the code claimed.

---

If you are evaluating this repository as an employer: the honest one-line summary is
*"a working dashboard running on a de-identified, perturbed extract of a real registry"*, and the
generator script above is the evidence for that claim.

---

## What it does

Six modules, each a self-contained Shiny module with its own UI and server function:

| module | file | lines | what it shows |
|---|---|---:|---|
| Overview | `R/mod_overview.R` | 146 | Dataset dimensions, structure and completeness summary |
| Interventions | `R/mod_interventions.R` | 125 | Intervention counts and distributions, filterable by DeGIR module |
| Complications | `R/mod_complications.R` | 189 | SIR complication grades A–F, and complication rates per module |
| Success rates | `R/mod_success.R` | 204 | Erfolg / Teilerfolg / Misserfolg per intervention |
| Radiation doses | `R/mod_doses.R` | 197 | DLP, DAP and CTDI dose metrics by intervention |
| About | `R/mod_about.R` | 66 | Project context, method and the data disclaimer |

Supporting code:

| file | lines | role |
|---|---:|---|
| `app.R` | 147 | Entry point: UI layout, server logic, module orchestration |
| `R/utils_i18n.R` | 177 | The DE/EN translation dictionary and lookup helper |
| `R/utils_filters.R` | 97 | Central filtering logic shared by every module |
| `R/utils_plots.R` | 61 | Shared plot theme and colour palette |
| `www/custom.css` | 44 | Styling on top of the bslib Flatly theme |

**1,409 lines of R across 10 files.**

### Design notes

- **Global filters, local modules.** The sidebar (clinic, date range, intervention, DeGIR module)
  feeds one central reactive; every module consumes it. Changing a filter updates all six tabs at
  once, and there is a single reset control.
- **Benchmark comparison.** Modules plot a selected clinic against the all-clinic benchmark, which
  is the comparison a registry actually exists to support.
- **Bilingual by construction, not by translation layer.** Every user-visible string is looked up
  through `utils_i18n.R`; adding a language means adding a column to that dictionary, not editing
  six modules.
- **English tooltips on German clinical terms** in the data tables, since the intervention
  vocabulary is German but the audience may not be.

---

## Running it locally

```r
install.packages(c(
  "shiny", "bslib", "bsicons", "plotly", "DT", "dplyr", "tidyr", "stringr",
  "forcats", "lubridate", "scales", "readr", "shinycssloaders", "htmltools"
))

shiny::runApp()
```

The app reads `data/synthetic_rawdata.rds`, which is committed, so it runs immediately after
cloning — no data preparation step and no credentials.

`scripts/generate_synthetic_data.R` is included for transparency about how that file was made.
It cannot be run from this repository, because it reads the real extract, which is not here.

---

## Repository layout

```
app.R                      entry point
R/                         six modules + three utility files
data/synthetic_rawdata.rds the de-identified, perturbed sample the app runs on
scripts/                   the data-generation script, and the review prompts (below)
www/custom.css             styling
```

### On the files in `scripts/`

`scripts/gemini_*.md` and `scripts/how_to_review.md` are the prompts used to drive an LLM through
independent code review, a debugging pass and the bilingual i18n implementation. They are kept in
the repository deliberately rather than tidied away: they are an accurate record of how the code
was actually produced and reviewed, and the review passes they specify found real defects.

One of those defects is worth naming. A `renderUI` timing bug left four benchmark modules drawing
empty plots: `updateSelectInput` was being called before the `renderUI` that creates the input had
completed, so the update landed on a control that did not yet exist. It produced no error and no
warning — just blank panels. The fix was to correct the initialisation order, and it is the
second commit in this repository.

---

## Author

Dr. Thejus Mahajan — https://github.com/thejusmahajan

Built during a practical placement at HealthTwiSt GmbH, Berlin, alongside a refactor of the
production pipeline that feeds this registry.
