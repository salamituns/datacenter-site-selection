# The cadastre census — inventory before diligence

Companion to [`nationwide-brief.md`](./nationwide-brief.md) and
[`licking-cadastre-probe.md`](./licking-cadastre-probe.md). The probe
answers five questions about one county. The census answers one question
about all of them: **does public cadastral parcel data exist here, where,
and can it be counted?**

## Why

The parcel tier is nine regions of 554. The other 545 are screening
cells — ranked leads with no diligence underneath, because nobody has
inventoried which of those counties publish parcel data at all. Ohio
expansion happened because Licking was probed by hand; that path does
not scale to 545 counties. The census is the machine that replaces it:
the queue that says which counties a deep probe (the five-question
format) is worth an afternoon on, before anyone spends the afternoon.

## Method: two discovery paths, one verification rule

**County search.** ArcGIS Online's public sharing index — the same
index that surfaces every county service the nine adapters use. Hits
are filtered and scored: service types only, "parcel" in title or tags,
and the county's identity in the title or the publishing account. The
floor matters more than the ranking: a hit with no county token
anywhere is rejected, so `Regrid USA Nationwide Parcel Boundaries` and
the neighbouring county's service can never score for a county they do
not cover.

**State programs.** Six statewide services, each verified by hand on
2026-09-22 before the census first ran:

| State | Service | Owner |
|---|---|---|
| NC | North Carolina Parcels (Polygons) | nconemap |
| IN | Parcel Boundaries of Indiana Current | IndianaMap |
| NJ | Parcels and MOD-IV Composite of New Jersey | NJOGIS |
| OH | Ohio Statewide Parcels Public View | ogrip_agol |
| MD | Maryland Parcel Boundaries | mdimapdatacatalog |
| TN | Tennessee Property Boundaries Public Use | tnmap_oir |

Virginia is the seventh, differently: VGIN publishes a statewide parcel
**file geodatabase** — downloadable, not REST-queryable — so it is
recorded as a *candidate* on every VA region, with the reason in the
note. DE is covered by FirstMap's per-county services, which the county
search finds on its own. MI, WV, KY, IL and PA have no authoritative
statewide service the census could verify; their coverage comes from
the county search. Commercial aggregators (Regrid, First American) are
deliberately absent: the census records what a government publishes
itself.

**Verification.** Every candidate is checked against the region's own
bounding box: the layer must describe itself as polygons, and a count
query with the bbox as the envelope must answer. A count is presence
proven, not presence assumed — the same rule as every layer in this
engine. Allen County, Indiana verified at 169,325 parcels in its bbox
from the statewide service; that number came from the service, not from
a claim on a website.

## Evidence classes

- **verified** — the service answered, the layer is polygons, a count
  was taken against the region bbox. A verified service with *zero*
  features in the bbox is still verified, with its zero recorded.
- **candidate** — found but uncheckable today (endpoint down, no
  polygon layer, count refused). Different from nothing.
- **none_found** — the sentinel row. Searches ran and nothing relevant
  surfaced, so the county is censused and a re-run will not repeat it.
  The claim is exactly what was searched: **the ArcGIS Online index.**

## The blind spot, named

The county search sees ArcGIS Online, not the internet. Counties that
self-host ArcGIS Server without publishing to ArcGIS Online are
invisible to it — and two of the nine live adapters are exactly that
(Loudoun at `logis.loudoun.gov`, Licking at
`gis.lickingcounty.gov`; both would read `none_found` to this search).
So a `none_found` row means "not in the index", never "does not exist".
The six state programs carry their states entirely; the states where
the blind spot bites are MI, WV, KY, IL and PA. The follow-up, when
their queue positions matter, is a second pass that reads county web
maps in the index and extracts the self-hosted service URLs they
reference — a technique, not a rewrite.

## The queue

`v_cadastre_queue` is one row per censused region: verified and
candidate source counts, and the best bbox feature count from a county
service (`best_county_count`) and from a statewide program
(`best_state_count`). County services outrank statewide programs at
equal counts — a county CAMA join is usually richer than a statewide
standardized layer. The census does not decide buildability: a verified
source means the five-question probe starts with data on the table, not
that it passes.

## Running it

```
worker/.venv/bin/python cadastre_census.py --state IN --limit 22   # one state
worker/.venv/bin/python cadastre_census.py --list                 # progress
```

Progress is the table, not a file: a county is censused when it has a
row (including its sentinel), so re-runs skip finished counties and a
crash loses nothing. `--redo` re-censuses, `--dry-run` verifies without
writing. Writes go through the service role to `cadastre_sources`
(release30 migration); RLS mirrors `parcel_decisions` — authenticated
reads, no anon rows, no write policies of any kind.

## Results (full run, 2026-09-22)

544 regions censused, 0 failed. **277 of 544 (51%) have at least one
verified public parcel source** — data on the table for a five-question
probe, today. 100 more are candidate-only, and 167 carry only the
sentinel: nothing in the ArcGIS Online index. Per state:

| State | Regions | Verified | Read |
|---|---|---|---|
| IN | 22 | **22** | IndianaMap carries every county |
| MD | 24 | **24** | mdimapdatacatalog carries every county |
| NJ | 21 | **21** | NJ OGIS MOD-IV carries every county |
| OH | 83 | 74 | OGRIP carries 74; 9 counties score only as candidates |
| NC | 24 | 24 | OneMap plus county CAMA services |
| DE | 3 | 3 | FirstMap per-county services |
| TN | 3 | 3 | TNMap |
| VA | 127 | 77 | 77 via county services; VGIN gdb is a candidate on all |
| PA | 67 | 15 | PASDA county layers where published; 14 nothing in index |
| IL | 25 | 7 | Self-hosted blind spot bites hardest here among the searched states |
| MI | 6 | 2 | |
| KY | 83 | 2 | 80 nothing in the index — the blind-spot state |
| WV | 55 | 3 | 52 nothing in the index |

The "Verified" column counts regions, not source rows (one region can
verify several services; Ohio has 157 verified rows). The none_found
states are exactly the predicted ones — no statewide program and
county GIS that self-hosts. The counts say the same thing from the
other side: the largest verified county sources are IL-Cook (1.42M),
PA-Montgomery (1.05M), MD-Baltimore (674K), PA-Allegheny (587K),
OH-Cuyahoga (565K), NJ-Bergen (536K) — every one a state program or a
publishing county.

What the census buys: the screening tier is no longer undifferentiated
leads. `v_cadastre_queue` ranks all 544 by what is actually there, and
the second pass (county web maps → self-hosted service URLs) has a
named target list: KY 80, WV 52, IL 16, PA 14, MI 4, DC 1.

## The second pass — web maps, and two statewide services nobody had indexed

Run 2026-09-28 over the 267 regions the first pass left unverified
(`cadastre_census.py --web-maps`, release31).

**Method.** ArcGIS Online's index holds a county's *web maps* even when
the county's server is self-hosted, and a web map is a JSON document
listing the layer URLs it draws. The pass searches up to 40 web maps per
county, walks their operational layers (group layers included), and
keeps a layer only when it is

- **self-hosted** — any host but `*.arcgis.com`. Hosted services were the
  first pass's whole search space; what web maps add there is re-uploads.
  Probing Licking showed exactly that: its hits were student coursework
  copies (`services8.arcgis.com`, `*_virginiatech` owners), while
  Loudoun's maps led straight to `logis.loudoun.gov`.
- **a parcel layer** — "parcel", "taxmap" or "cadastre" in the title or
  the URL path, and not a PLSS survey grid, district, label or point
  layer (`is_parcel_layer`). BLM's PLSS service, in the `Cadastral`
  folder, was the false positive the probe actually hit.

Each surviving URL is verified by the first pass's rule — polygon layer,
bbox count answers — and recorded as `discovered_via = 'web_map'`. The
publisher recorded is the URL's **host**, not the map's author: a
student's map pointing at a county server still found the county's
server. Every second-passed region gets a web-map sentinel
(`(none: web maps)`) when its maps found nothing, so re-runs skip it and
the claim stays exact: *no indexed web map references a self-hosted
parcel layer*.

**Self-hosted statewide programs.** Probing for the pass found two
statewide services outside the index, now queried directly:

| State | Service | Note |
|---|---|---|
| WV | WV GIS Technical Center `Planning_Cadastre/WV_Parcels` | compiled from county assessors + WV Property Tax Division |
| PA | PA DEP `Parcels/PA_Parcels` | self-described **partial** dataset: a count proves presence, not county-complete coverage |

Kentucky's state server (`kygisserver.ky.gov`) hosts one county PVA
service (Webster), not a program.

**A security fix on the way.** `v_cadastre_queue` had been created without
`security_invoker`, so it ran as `postgres`, bypassed `cadastre_sources`'
RLS, and Supabase's default privileges had granted `anon` every privilege
on it — the census was anonymously readable over REST. release31b sets
`security_invoker = true` and leaves `authenticated` with SELECT only;
anon now gets 401 on the view and no rows from the table (verified live).

### Results (full run, 2026-09-28)

267 regions second-passed, 0 failed. **115 gained a verified source with
1,000+ parcels in the bbox** (a count of 0, or a few hundred at a county
edge, is recorded but not counted as a gain here):

| State | Gap before | Gained | How |
|---|---|---|---|
| WV | 52 | **52** | WVGISTC statewide (50), county/state layers in web maps (Jefferson's own `gisarcweb.jeffersoncountywv.org`, plus Grant, Hardy, Logan on WVGISTC) |
| PA | 52 | **49** | PA DEP partial statewide (49); McKean's own server via web maps |
| VA | 50 | 9 | Bedford, Harrisonburg, James City, Staunton on their own servers; five on a neighbour's (below) |
| KY | 81 | 4 | Kenton (LINK-GIS), Scott (Georgetown-Scott planning); Campbell and Pendleton on Kenton's server |
| OH | 9 | 1 | Richland (`maps.richlandcountyoh.us`) |
| IL | 18 | 0 | Boone and Kane servers found but refused counts — recorded as candidates |
| MI | 4 | 0 | |
| DC | 1 | 0 | DC calls parcels "owner polygons"/"lots"; the filter's vocabulary misses it |

**Seven gains looked like a neighbour's service**, because the check is a
bbox and adjacent bboxes overlap. The outline-coverage check (below)
settled them the same day, and mostly the other way: six are real.

### Outline coverage — settling the bbox ambiguity (release32)

`cadastre_census.py --outline` asks each verified layer, at 24 points on a
grid inside the county's own Census outline (inset 800 m past the 1:20m
generalisation), whether a parcel is there. `outline_coverage` is the
share that hit. A county's own layer covers most of its land — the misses
are roads and water; controls measured 0.75 (Harrisonburg, a city) to
1.00. A neighbour's layer covers almost none.

| Region | Layer | Coverage | Verdict |
|---|---|---|---|
| KY-CAMPBELL | LINK-GIS `Parcels_CC` (38,039) | 1.000 | covered — LINK-GIS is regional |
| KY-PENDLETON | LINK-GIS `Parcels_PC` (9,049) | 0.958 | covered |
| VA-ISLEOFWIGHT | HRSD regional parcels (134,500) | 0.958 | covered |
| VA-SOUTHAMPTON | HRSD regional parcels (24,593) | 1.000 | covered |
| VA-MANASSASCITY | Prince William (18,287) | 1.000 | covered |
| VA-MANASSASPARKCITY | Prince William (5,935) | 1.000 | covered |
| VA-WILLIAMSBURGCITY | James City (6,354) | 0.000 | **neighbour — not a source** |

It also caught a false gain the bbox rule had passed: **KY-KENTON's**
recorded rows were LINK-GIS's *subdivisions* service (coverage 0.000) —
the 4-candidate cap had filled before Kenton's parcel layer was reached.
LINK-GIS publishes one layer per county on one service (`Parcels_CC`,
`Parcels_KC_PVA`, `Parcels_PC`); `Parcels_KC_PVA` covers Kenton at 0.917
with 64,580 parcels and is now recorded, noted as found through its
neighbours' web maps.

**Coverage needs the count beside it.** A layer of a few big polygons
covers a county completely: WV-HARDY's tax districts (17 features) and a
Staunton boundary layer (1) both read 1.000. `best_outline_coverage` in
`v_cadastre_queue` therefore reads only layers with 1,000+ features in
the bbox (release32b) — coverage says the layer reaches all of the
county, the count says it is divided like parcels.

### The statewide programs, measured (2026-09-29)

Spillover is worse for a statewide layer than a county one: a county
server reaches into its few neighbours' boxes, a statewide layer into
every uncovered county bordering a covered one.

**WV — WVGISTC holds.** 49 of 50 rows cover their county at 0.833–1.000;
WV-TUCKER reads 0.708, below the line but plainly its own county's
layer. The remaining three (Grant, Hardy, Logan) were already confirmed
on their web-map rows. All 52 West Virginia regions are real sources.

**PA — DEP's "partial" is partial.** 35 counties covered (0.750–1.000),
PA-SOMERSET partly (0.333), and **14 not at all** (0.000–0.042): Armstrong,
Beaver, Bradford, Butler, Cameron, Carbon, Fayette, Luzerne, McKean,
Mercer, Monroe, Montour, Warren, Washington. Their bbox counts were all
neighbours' parcels — PA-WASHINGTON's 385,520 is Allegheny's and
Westmoreland's, and it covers 0.000 of Washington. McKean survives on its
own server (0.958); the other twelve that had passed the 1,000 floor were
false gains.

**Net, second pass:** **102 of 267** regions gained a source that covers
the county itself — WV 52, PA 37 (Somerset partial), VA 8, KY 4, OH 1 —
down from the 115 the bbox count claimed. Every one is outline-measured.

What is left — 165 regions, KY 77 the bulk — is what the index cannot
reach by any route: counties whose assessors publish through vendor
viewers (qPublic, Schneider Beacon, PVA sites) rather than ArcGIS.
Finding those would mean scraping vendor sites, which is a different
project with different terms of use; the census stops here.

### The first pass's statewide programs, measured (2026-09-29)

PA DEP showed a bbox count can credit a county with its neighbours'
parcels, so the six programs behind most of the first pass's 277 got
the same run: 162 rows, 0 failed.

| State | Regions | ≥ 0.75 | 0.25–0.75 | < 0.25 |
|---|---|---|---|---|
| OH | 68 | 68 | 0 | 0 |
| MD | 24 | 24 | 0 | 0 |
| IN | 22 | 22 | 0 | 0 |
| TN | 3 | 3 | 0 | 0 |
| NJ | 21 | 19 | 2 | 0 |
| NC | 24 | 18 | 6 | 0 |

**No false gains.** Every one of these programs is complete statewide, so
unlike PA DEP there was no uncovered county beside a covered one to
spill into. The eight below 0.75 read as water, not missing data (not
checked point by point): NC's six are the sound counties — Dare 0.292,
Currituck 0.500, Hyde 0.583, Perquimans 0.583, Tyrrell 0.625, Pamlico
0.667, around Albemarle and Pamlico Sounds and the Outer Banks — and
NJ-OCEAN (0.708) holds Barnegat Bay. Sample points land in water inside
the outline, where no parcel is. NJ-UNION (0.667) is dense urban land
with a county service of its own besides.

The lesson for the measure: **coverage undercounts water counties.**
Excluding water from the sample (the Census TIGER area-water layer,
subtracted from the outline before the grid is laid) would fix it; until
then a coastal county below 0.75 is a question, not a verdict.

The first pass's per-county services (`county_search`) are still
bbox-verified only — a county's own service rarely claims a neighbour,
but the Kenton case shows a recorded row can be the wrong layer of the
right server.

## Water excluded, every row re-measured (release33, 2026-09-29)

The sound counties' low coverage was water, as suspected. The worker now
subtracts each county's TIGER/Line area water (buffered 100 m) from the
inset outline before laying the grid; `outline_method` records which
measurement a row holds, and `--outline` re-measures any row not on the
current method, so the column never mixes two. Before → after, same
layers: NC-DARE 0.292 → 0.958, CURRITUCK 0.500 → 1.000, HYDE 0.583 →
1.000, PERQUIMANS 0.583 → 1.000, TYRRELL 0.625 → 1.000, PAMLICO 0.667 →
1.000, NJ-OCEAN 0.708 → 0.958. NJ-UNION, inland, stayed at 0.667 — its
misses are road, not water, which is the control that says the fix
removes water and nothing else.

The run re-measured all 620 verified rows, including the first pass's
per-county services, which had never been outline-checked.

### What that turned up in the first pass

**Four per-county services cover none of their county**, beside a fifth
now fixed: MI-CASS, VA-CHESAPEAKECITY, VA-HENRY (0.000) and PA-ERIE
(0.042). KY-FAYETTE was the fifth: its recorded row was a hosted
`CDParcels` subset (2,225 features, 0.000). Lexington's own layer is
`property/MapServer/1` — 114,373 parcels, 0.917 — now recorded. Its web
maps still point at `parcels/MapServer`, which the server no longer
publishes, and that surfaced a bug: ArcGIS Server reports a missing
service as HTTP 200 with an `{"error": …}` body, which the census read
as an answer ("no polygon layer") rather than as no answer. `get_json`
now treats an error-only body as no answer.

**Sixty regions the first pass called verified have no parcel-sized
layer at all** — every verified row counts under 1,000 features in the
bbox, most of them 0 or 1. They are search hits on layers that carry
"parcel" in the name without being a county's parcels: a single
preserved-farm parcel, a pipeline-easement layer, a 1-feature extract.
51 are in Virginia, where the VGIN statewide file remains a candidate on
every region; the others are OH-PIKE, OH-ROSS, OH-WARREN, OH-WASHINGTON,
KY-GREEN, PA-LAWRENCE, PA-MERCER, PA-PHILADELPHIA and PA-PIKE.

### The census, measured

| | Regions of 544 |
|---|---|
| A layer covering ≥ 0.75 of the county (water excluded) | **317** (58%) |
| Partly covered, 0.25–0.75 | 7 — NJ-UNION, IL-DUPAGE, WV-TUCKER, VA-CHARLOTTESVILLECITY, PA-SOMERSET, VA-KINGWILLIAM, VA-MATHEWS |
| Verified layer, but it covers < 0.25 of the county | 17 |
| Verified rows, none parcel-sized | 60 |
| No verified source | 143 |

**This replaces the earlier headline.** "277 of 544 have proven public
parcel data" (first pass) and "~379" after the second pass were bbox
counts: they credited counties with their neighbours' parcels, with
single-parcel layers, and with layers of the wrong thing. Measured
against the county itself, the figure is 317. Two verified rows remain
unmeasured because their services answered fewer than half the points
(PA-BUCKS preserved parcels, VA-HANOVER pipeline parcels — neither a
county parcel layer).

Still open, cheaply: the 17 zero-coverage and 60 non-parcel regions are
exactly the queue for a targeted look at each county's own server —
Fayette and Kenton both turned out to have a good layer the census had
recorded wrongly, not no layer.

## The targeted pass — 77 regions recorded wrongly (release34, 2026-09-29)

Kenton and Fayette each had a good layer the census had recorded wrongly
(a candidate cap, a renamed service). `cadastre_census.py --targeted`
does both fixes for every region with verified rows but no parcel-sized
layer covering 0.75 — 84 regions: the 77, plus the 7 partial — and then
outline-measures whatever it recorded:

- **the self-hosted statewide programs**, now including **VGIN's REST
  service** for Virginia (`vginmaps.vdem.virginia.gov/.../VA_Parcels`).
  The first pass could only record VGIN's statewide *file* as a download
  candidate; the REST service the search index names lives on a host
  (`gismaps.vdem.virginia.gov`) that no longer resolves.
- **web maps with the candidate cap raised** from 4 to 12;
- **the `/rest/services` directory** of every self-hosted server already
  tied to the region, recorded as `discovered_via = 'host_directory'` —
  the server's own current word on what it publishes.

The same pass then ran on Virginia's 41 regions with no source at all
(`--targeted --include-unsourced --state VA`), since VGIN answers for
them too.

**Result: 408 of 544 regions (75%) now have a layer covering ≥ 0.75 of
the county**, up from 317. VGIN alone covers 86 Virginia regions, 40 of
them previously sourceless; the rest came from county servers —
Chesapeake's own, HRSD, Spotsylvania's directory, `gis.leoc.net`.

| State | Covered | Partial | None |
|---|---|---|---|
| VA | 122 / 127 | 3 | 2 |
| OH | 73 / 83 | 0 | 10 |
| WV | 54 / 55 | 1 | 0 |
| PA | 50 / 67 | 1 | 16 |
| IN, MD, NC, TN, DE | 76 / 76 | 0 | 0 |
| NJ | 20 / 21 | 1 | 0 |
| IL | 6 / 25 | 1 | 18 |
| KY | 6 / 83 | 0 | 77 |
| MI | 1 / 6 | 0 | 5 |
| DC | 0 / 1 | 0 | 1 |

**Still recorded but not covering (22):** fifteen PA counties (Armstrong,
Beaver, Bradford, Butler, Cameron, Carbon, Erie, Fayette, Luzerne,
Mercer, Monroe, Montour, Pike, Warren, Washington — most of them the
counties PA DEP's partial layer does not reach), OH-PIKE, OH-ROSS, OH-WARREN, OH-WASHINGTON, KY-GREEN,
MI-CASS, and VA-RAPPAHANNOCK — which VGIN does not carry, presumably a
locality that has not submitted to the data call. For these the three
searches found no public layer of the county's own.

**Partial (7):** IL-DUPAGE 0.708, VA-ARLINGTON 0.708, NJ-UNION 0.667,
VA-CHARLOTTESVILLECITY 0.667, WV-TUCKER 0.667, VA-ALLEGHANY 0.625,
PA-SOMERSET 0.333. The urban ones read as road surface, not missing data.

**VA-GLOUCESTER, measured on retry: 1.000.** The Census host answered its
2024 area-water file with a "Request Rejected" page — while its
neighbours and its own 2023 file downloaded normally, so the refusal was
the file's, not this machine's. `county_water` now falls back to the
prior TIGER vintage when the current one is refused, as the county
shapefile is the fallback for roads: a different official file, not a
way round the refusal. That makes **409 of 544 regions (75%)** covered.

## Kentucky, and a catalog of county endpoints (release35, 2026-09-30)

Kentucky's 77 unsourced regions were invisible to every earlier path, for
two measured reasons. Its services say "Ky PVA Hardin Parcels", not
"Kentucky", and the first pass's query required the state's full name.
And its county data lives on county, PVA and area-development-district
servers the index does not list. Most Kentucky PVAs publish only through
vendor viewers (qPublic, Beacon), whose terms bar automated access; the
census does not scrape them, and the Department of Revenue's mapping
program sells its data, which this project does not buy.

The targeted pass gained three things:

- **an endpoint catalog.** An ArcGIS Online account, `GDITAdmin`, keeps
  items titled "Parcels - <ST> - <County> County" — 1,079 nationwide, 20
  in Kentucky — each pointing at the publisher's own endpoint. It carries
  no description, so it is an index only: the recorded owner is the
  endpoint's host, and every layer passes the same checks. Recorded as
  `catalog`, matched on the exact county title so a neighbour's entry
  cannot answer.
- **an abbreviated-state search**: the first pass's query with `KY` beside
  `Kentucky`, scored and floored exactly as before.
- **a state-wide host pool**: every self-hosted server known anywhere in
  the state (11 in Kentucky), its directory read once per run and
  searched for services *named for the county* — how a regional server
  (Bluegrass ADD keeps Boyle's parcels in a `Boyle/` folder) could answer
  for a member county the census never tied it to.

### A layer-choice bug, found on Boone

Boone County publishes thirteen parcel layers in one service. The census
tested the first two in list order — "Airport Owned Parcels", outline and
shaded (1,148 features, 0.125) — and never reached "Tax Parcels"
(54,873). `choose_layers` now ranks a service's layers by `layer_rank`:
the complete parcel layer first, tax/cadastre next, subsets ("owned",
"HOA", "residential", "exempt"…) after. The 1,000-feature floor had
already kept Boone's "Clerk Property Groupings" (107 features, 1.000)
from counting — coverage says a layer reaches the whole county, the
count says it is divided like parcels.

Re-running the targeted pass with the fix over every uncovered region
(31) and Kentucky (74) added eight:

| Region | Source | Parcels | Coverage |
|---|---|---|---|
| KY-BOONE | county server, `Tax Parcels` / `All Parcel Types` | 56,013 | 1.000 |
| KY-MADISON | county server (catalog + directory) | 40,293 | 0.958 |
| KY-FRANKLIN | catalog → hosted `1319Parcels` † | 22,627 | 1.000 |
| PA-ERIE | PASDA (Penn State clearinghouse), via the PA pool | 112,708 | 0.917 |
| PA-MONROE | catalog → `monroegis.org` | 105,985 | 1.000 |
| PA-PIKE | county server, via the PA pool | 62,824 | 0.958 |
| PA-CARBON | catalog → `gis.carboncounty.com` | 48,666 | 0.958 |
| PA-BRADFORD | hosted layer, account `TLabudaLDG` † | 34,983 | 1.000 |

† **Not confirmed to be the government's own publication.** Bradford's
layer is a private account's; Franklin's catalog entry points at a
hosted service whose publisher the census cannot name. Both cover their
county completely, and the first pass accepted hosted services on the
same terms, but a deep probe should find the county's own source before
relying on either.

**Dead ends, recorded:** Bluegrass ADD's server (`maps2.bgadd.org`)
resolves but refuses connections from outside; Hardin's PVA service on
the state server is still listed in ArcGIS Online and gone from the
server's directory.

**The census now: 417 of 544 regions (77%)** carry a layer covering
≥ 0.75 of the county. Kentucky holds 9 of its 83. The 74 left there are
what the free, public, non-scraping routes cannot reach. The catalog
also lists 59 Illinois and 56 Pennsylvania entries; the PA ones have now
been through the targeted pass, the Illinois ones not yet — IL's 18
unsourced regions are the natural next run
(`--targeted --include-unsourced --state IL`).

## Illinois (2026-09-30)

The catalog names 11 of Illinois's 18 unsourced regions. Running the
targeted pass on them (plus partial IL-DUPAGE) first surfaced a matching
bug: the Census spells **LaSalle, DeKalb, Jo Daviess**, the catalog
"La Salle County". `catalog_urls` now reads the state's catalog once and
compares county names with spacing and punctuation removed — dropping the
word "county" but never "city", since Virginia has Richmond County *and*
Richmond City and neither may answer for the other.

**Eight regions gained coverage; Illinois holds 14 of 25.**

| Region | Source | Parcels | Coverage |
|---|---|---|---|
| IL-KANE | county's ArcGIS account (`KaneCountyILGIS`) | 187,336 | 0.875 |
| IL-LASALLE | county server `gis.lasallecounty.org` (catalog) | 72,241 | 1.000 |
| IL-KENDALL | county server `maps.co.kendall.il.us` (catalog) | 58,672 | 0.917 |
| IL-DEKALB | county's ArcGIS account (`DeKalbGIS`) | 45,407 | 0.875 |
| IL-HENRY | hosted layer, vendor-served † | 31,932 | 1.000 |
| IL-BUREAU | hosted layer, vendor-served † | 27,711 | 1.000 |
| IL-BOONE | county server `maps.boonecountyil.org` | 24,319 | 1.000 |
| IL-MARSHALL | hosted layer, vendor-served † | 13,245 | 1.000 |

† Bureau, Henry and Marshall sit in one shared hosted organisation, with
a copy under a `Magnasoft` account — a GIS outsourcing firm, most likely
serving the three counties. Complete, but **not confirmed to be the
county's own publication**, like Bradford and Franklin.

**Five catalog endpoints failed, each for its own reason — recorded as
candidates, never as absence:**

| Region | Why |
|---|---|
| IL-CARROLL | "Token Required" — the layer needs a login, so it is not public |
| IL-KANKAKEE | "Token Required" |
| IL-FORD | TLS certificate fails verification; the census does not disable it |
| IL-LEE | the county server does not accept connections |
| IL-WOODFORD | the regional server (`centralilmaps.com`) no longer has a Woodford folder — withdrawn, not renamed |

Jo Daviess, Livingston, Ogle, Stephenson and Winnebago are in no catalog
and turned up nothing on any path.

**The census now: 425 of 544 regions (78%)** carry a layer covering
≥ 0.75 of the county; 7 partial; 112 without.

## Pennsylvania: PASDA's own statewide layer (2026-09-30)

Pennsylvania's twelve uncovered regions had already been through every
path, so the first question was whether the directory crawl's caps
(40 folders, 200 services) had truncated PASDA, whose server gave Erie.
They had not: `mapservices.pasda.psu.edu` holds 173 services, two named
for parcels, none for these counties.

PASDA's **statewide compilation** lives elsewhere. Dataset 1696,
"Pennsylvania Parcels (Available)" (August 2026 build, self-described
incomplete, county parcels added as submitted), is served from
`apps.pasda.psu.edu/.../PA_Parcels/MapServer/1` — a host no web map or
catalog entry had pointed at. It is now Pennsylvania's second
statewide program beside PA DEP (the table takes a list per state now);
each carries counties the other lacks.

**Seven regions gained coverage; Pennsylvania holds 62 of 67.**

| Region | Parcels in bbox | Coverage |
|---|---|---|
| PA-WASHINGTON | 528,912 | 1.000 |
| PA-LANCASTER | 442,743 | 0.917 |
| PA-BUTLER | 110,689 | 0.958 |
| PA-FAYETTE | 97,288 | 1.000 |
| PA-MERCER | 63,277 | 1.000 |
| PA-WARREN | 33,134 | 0.958 |
| PA-MONTOUR | 12,757 | 1.000 |

**Still uncovered:** Armstrong, Beaver, Cameron, Luzerne (neither
statewide layer carries them, and nothing else surfaced) and Somerset
(PA DEP, 0.333).

**The census now: 432 of 544 regions (79%)** carry a layer covering
≥ 0.75 of the county; 7 partial; 105 without — Kentucky 74, Illinois 10,
Ohio 10, Pennsylvania 4, Michigan 5, DC 1, Virginia 1.

## Ohio: the data was there, the census had stopped asking (2026-09-30)

Ohio's ten uncovered regions — Montgomery, Warren, Wood, Ross,
Washington, Sandusky, Crawford, Pike, Williams, Wyandot — each held an
OGRIP statewide row stuck at `candidate`. The first pass could not count
them: OGRIP's service refuses the short envelope name, which `ccd0252`
fixed on 2026-09-22 *after* part of the first pass had run. The targeted
pass re-asks only the self-hosted statewide programs (WV, PA, VA), so
nothing ever asked OGRIP again. Measured directly, OGRIP covers all ten
at 1.000.

**`--reverify`** is the general fix: every `candidate` row with a live
URL is verified afresh by today's rule — the envelope fix, the error-in-200
fix, the layer ranking — upserted in place, and outline-measured if it now
verifies. Rows that still fail stay candidates with today's reason. On
Ohio's 60 candidate URLs it verified 26.

Two more defects surfaced on the way:

- **Counts time out on big counties.** OGRIP took more than 45 s (the
  request timeout) to count Montgomery's 322,135 parcels, and later
  answered the same query in 14 s — intermittently slow, not broken.
  Bbox counts now get `COUNT_TIMEOUT = 180` s, and a count that still
  fails leaves the row a candidate for the next `--reverify`, as
  Montgomery's did once before verifying.
- **`checked_at` never moved.** The column default fires on insert only,
  so an upsert that re-verified a row kept the first pass's date — a row
  checked today claimed to have been checked on 2026-09-22. `_row` now
  stamps the time on every write.

**Ohio holds 83 of 83. The census now: 442 of 544 regions (81%)** carry a
layer covering ≥ 0.75 of the county; 7 partial; 95 without — Kentucky 74,
Illinois 10, Michigan 5, Pennsylvania 4, DC 1, Virginia 1.

The other 397 candidate URLs across the census have not been re-verified
yet (`cadastre_census.py --reverify`); Ohio suggests some of them are
stale in the same way.

### The census-wide re-verify (2026-09-30)

`--reverify` over every candidate with a live URL (442): 80 verified, but
**no region gained coverage** — the total stays 442 of 544. The 80 were
stale twins: the first pass had recorded "service did not answer" at
layer −1 beside a row that verified the same service at a real layer,
and all 69 regions they belong to were already covered (IL-DUPAGE
excepted, partial at 0.708). `--reverify` now skips a candidate whose URL
already has a verified row for the same region; the twins themselves are
kept as the first pass's record of that day.

What remains unverified is real, as of today — 361 URLs:

| Reason | URLs |
|---|---|
| service did not answer | 317 |
| no polygon layer at the URL | 38 |
| layer did not answer a bbox count | 6 |

"Did not answer" is one bucket for several causes the Illinois run
showed apart by hand — a login wall ("Token Required", which ArcGIS
returns as HTTP 200), a refused connection, a TLS failure, a name that
no longer resolves. The census does not yet record which; distinguishing
them would say which are worth asking again and which never will be.

## Who publishes the flagged layers, and why the rest do not answer (release36, 2026-09-30)

### Publishers, checked

Five covering layers had been flagged as not confirmed to be the county's
own. Checked against the owning ArcGIS organisations and the vendors'
and counties' own pages; the verdict is written into each row's notes.

| Region | Verdict |
|---|---|
| PA-BRADFORD | **county's own** — the best layer is now `bcmaps.bradfordco.org`, the county's server, found by the directory crawl after the private copy was flagged |
| IL-MARSHALL | **county's contracted mapper** — org `4YineAQdtmx0tv46` is The Sidwell Company, which lists GIS parcel mapping *and* website hosting for Marshall County, IL |
| IL-BUREAU | very likely the contractor — the county's public "Bureau County" map app lives in the same Sidwell org; not confirmed by the county |
| IL-HENRY | probably the contractor — same Sidwell org, but Henry runs its own GIS department and its site links no viewer; unconfirmed |
| KY-FRANKLIN | **weak** — an individual account (`cfallis2121`) in a private org; the service is described "January 2019 Parcels", its layer "Export_Output". It covers the county, but it is neither the county's own nor current |

### Failure reasons

`failure_reason` records why a candidate did not answer —
`login_required`, `forbidden`, `not_found`, `server_error`, `http_error`,
`timeout`, `tls`, `dns`, `unreachable`, `not_json`, `other` — classified
from ArcGIS error bodies (which arrive as HTTP 200), HTTP status, and the
requests exception, most specific first (`SSLError` and `ConnectTimeout`
are both `ConnectionError`s). A row that verifies clears its reason.

Re-verifying all 361 candidates to record them:

| Reason | Rows | Hosts | Regions |
|---|---|---|---|
| login_required | 247 | 8 | 215 |
| answered, no polygon layer | 39 | 9 | 32 |
| not_found | 20 | 14 | 15 |
| server_error | 18 | 13 | 15 |
| timeout | 16 | 11 | 10 |
| dns | 15 | 9 | 9 |
| forbidden, http_error, tls | 7 | 7 | 7 |

The login walls are nearly all one private account (`wharcgisdeveloper`)
keeping per-county copies behind a sign-in, on regions already covered
by something public. What matters is the **95 uncovered regions: only 13
have any failing lead at all** — the other 82 never produced a candidate
on any path. Of the 13:

| Reason | Uncovered regions | Retry? |
|---|---|---|
| login_required | IL-CARROLL, IL-KANKAKEE, PA-BEAVER, PA-LUZERNE | no — not public |
| not_found | IL-WOODFORD, KY-HARDIN, PA-ARMSTRONG, PA-LUZERNE | no — withdrawn |
| tls | IL-FORD | no — not by disabling verification |
| server_error | KY-SHELBY, PA-BEAVER, PA-CAMERON | yes |
| timeout | IL-LEE, KY-BOYLE, KY-CLARK | yes |

Six regions carry a failure that may clear on its own; a periodic
`--reverify` finds them if it does. The census holds at 442 of 544.
