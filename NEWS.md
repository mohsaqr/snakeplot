# snakeplot 0.4.2

## Bug fixes

* `timeline_snake()` counts every month a phase touches. With full dates a
  phase from 15 January to 10 March had two blocks instead of three, and a
  start on the 31st skipped February. A change of phase is labelled once
  when two rows in a row have the same role.
* Dates: one format is chosen for the whole vector, so
  `c("01/13/2024", "02/01/2024")` is read month-first instead of giving `NA`
  and 2 January. A vector that is mostly `NA` is parsed. A trailing `Z` is
  read as UTC and a UTC offset is kept.
* `activity_snake()` and `line_snake()` keep two dates that fall on the same
  weekday in separate bands. The time window is widened for timestamps in
  any accepted form. Events outside the window are no longer drawn on a
  neighbouring band: those wholly outside are left out with a note, the
  others are cut at the window's edge. A window with no whole hour (06:10 to
  06:50) is drawn instead of failing.
* Durations round into the hour (`"1h 0m"`, not `"60m"`), and a clock label
  off the hour shows its minutes (`"6:30AM"`).
* `survey_snake()` with `var` and `day`: ticks take the colour of their
  response level whatever the values are (2 to 4 no longer loses the top
  colour); with `sort_by` the ticks move with their band; bands are named
  after the day's value, not its rank.
* `sort_by = "net"` with an even number of levels sets the lower half against
  the upper half; a symmetric item now scores 0.
* Survey data given as factors or text are always read as responses, however
  few the respondents. Whole numbers with few rows are still read as counts,
  with a note. Levels come from every factor column, numeric text levels are
  ordered as numbers, and answers outside `levels` are reported.
* `survey_snake(facet = TRUE)` works when called inside a function, and
  `level_labels` works with numeric `levels`.
* `facet_snake()` gives rows with a missing group to no panel.
* An argument written out with its default value (`band_gap = 18` on a
  spiral) is kept instead of being replaced by the shape's own default.
* Clear errors for an unnamed `margin`, a single response level, `NA` counts
  and a phase that ends before it starts; a failed call no longer leaves the
  graphics margins changed. A single `tick_labels` value is drawn.
* Requires R 3.6.0 (the package already used `errorCondition()`).

# snakeplot 0.4.1

## New features

* `activity_snake()`, `sequence_snake()` and `timeline_snake()` draw a
  spiral with `orientation = "spiral"`: the bands are wound into one
  continuous ribbon from the centre outwards, one turn per band, with no
  U-turns. Every turn spans the same angle, so the same position lies on the
  same spoke in every turn.
  * In `activity_snake()` each day is one turn, read like a clock face: the
    hours are marked round the outside, and the label at 12 o'clock gives
    the clock time where one day's window ends and the next begins.
  * On the spiral and the meanders the ruler marks (`show_ticks`,
    `tick_labels`) are faint lines across the ribbon; no strokes stick out
    of it.
  * In `sequence_snake()` and `timeline_snake()`, `tick_labels` such as
    `month.abb` are labelled once round the outside, so one turn per year
    gives a calendar spiral. State names and transition labels follow the
    curve of the ribbon.
  * `start_from = "left"` winds clockwise, `"right"` anticlockwise; `flow`
    has no effect, since every turn runs the same way.
  * `as.data.frame()` of a spiral's layout gives one row per turn with its
    radii and angles.
* The same functions draw a wave with `orientation = "wave"`: one ribbon
  that meanders across the page, each band a vertical stroke between two
  half-turns, alternately down and up, with the data running on through the
  turns. `plot_width` sets the wave's height, from tall strokes down to a
  pure wave at `pi * (band_height + band_gap) / 2`; a shorter `plot_width`
  raises an error of class `snakeplot_bad_input`. Band labels sit beyond the
  turns; hours (`activity_snake()`) and `tick_labels` are marked beside the
  first stroke.
* Two more meanders, `orientation = "zigzag"` (slanted strokes joined by
  rounded corners) and `orientation = "serpent"` (the bends of a slithering
  snake, following the serpenoid curve of Hirose, 1993), work in the same
  way. Each band is `plot_width` long along the ribbon; a value too short for
  the shape raises `snakeplot_bad_input` with the minimum.

# snakeplot 0.4.0

## Changes

* The correlation arcs of `survey_snake(arc_fill = "correlation")` are now
  computed from respondent-level rows: Pearson r between adjacent items
  across the respondents who answered both (pairwise-complete), `NA` when
  fewer than three did or either item is constant among them. Previously
  they were computed from the response counts.
* `arc_fill = "correlation"` now requires raw responses (one row per
  respondent, one column per item). Counts input and the `var`/`day` (ESM)
  mode, which do not identify respondents, raise an error of class
  `snakeplot_no_respondent_data`.
* The returned `snake_layout` holds `correlations`, a data frame with one
  row per U-turn (`from`, `to`, `r`, `n`), so the printed values can be
  checked and reported.
* The legend entry for the arcs reads "Item r (arc)" and uses `arc_color`.
* Dates of date-times are taken in the time zone of the data. `as.Date()`
  converted through UTC, so in time zones east of UTC `timeline_snake()`
  labelled each phase one month early (a phase starting 2016-10 as
  "Sep 2016"), and the `timestamp` mode of `survey_snake()` measured the
  time of day of a prompt answered shortly after midnight from the previous
  midnight, placing its tick beyond the end of the band.
* `survey_snake()` restores the session's random number state on exit. It
  still seeds its tick jitter with `seed` (default 42), so plots are
  unchanged, but it no longer resets the caller's random number stream.

## Documentation

* New vignettes "Serpentine plots" and "Survey and experience sampling
  responses"; guides on sequences and timelines, daily activity, and
  palettes and layout; case studies on the bundled experience sampling
  data.

# snakeplot 0.3.0

* New `flow` parameter on all snake functions: `"snake"` (boustrophedon,
  default for most functions) or `"natural"` (all rows read left-to-right,
  default for `timeline_snake()` and `sequence_snake()`).
* New `multi_snake()` function for faceted multi-construct panels.
* New `sequence_snake()` function for categorical sequence visualization.
* New `timeline_snake()` function for state-transition timelines.
* Added Sonsoles Lopez-Pernas as package author.
* Bug fixes: survey_sequence arc gradient, survey_snake first end cap,
  multi_snake end cap polygon arguments, activity_snake arc labels.

# snakeplot 0.2.0

* 10 built-in color palettes via `snake_palettes` and `snake_palette()`:
  5 diverging (classic, earth, ocean, sunset, berry) and
  5 sequential (blues, greens, grays, warm, viridis).
* New `band_palette` parameter for custom band shading colors.
* New `bar_reverse` parameter to draw bars from highest level first.
* `ema_beeps` expanded from 500 sampled rows to full 11 474 beeps.
* Tick width capped for sparse daily data to prevent overly thick ticks.
* Dot size increased (cex 0.5 → 0.9) for better visibility.
* Vignette and README rewritten with `snake_palettes$ocean` examples.
* 100% test coverage (292 tests).

# snakeplot 0.1.0

* Initial release.
* `survey_snake()`: Survey response snake plots with distribution bars,
  tick marks, inter-item correlation arcs, faceting, and daily EMA support.
* `activity_snake()`: Daily activity timeline with event blocks and rug ticks.
* `survey_sequence()`: Stacked 100% horizontal bar plots in serpentine layout.
* `sequential_dist()`: Sequential palette variant of `survey_sequence()`.
* `line_snake()`: Continuous intensity line plot (experimental).
* `facet_snake()`: Generic multi-panel faceting wrapper.
* Three bundled datasets: `ema_emotions`, `student_survey`, `ema_beeps`.
