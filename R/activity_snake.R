#' Plot daily activity as a serpentine timeline of days
#'
#' @description
#' `activity_snake()` draws an activity snake plot, which shows when events
#' occur over many days. Each day is a band spanning the same time-of-day
#' window, and consecutive days are joined by U-turns, so a long run of days
#' fits in one panel while their order is kept. Events appear as thin ticks
#' (instantaneous events) or as blocks whose width is the event's duration,
#' which places daily rhythms, gaps and irregular days side by side for
#' comparison.
#'
#' The function takes event times as a vector of timestamps, a data frame of
#' timestamps, or a data frame of day, start time and duration. It draws one
#' band per day on a dark ribbon, with hourly gridlines, an hour axis, day
#' labels carrying the day's total duration or number of events, and the
#' clock time at each U-turn. Bands can alternate direction
#' (`flow = "snake"`) so that time runs on through each U-turn, or all read
#' in the same direction (`flow = "natural"`); the layout can be horizontal,
#' vertical, a spiral with one turn per day read like a clock face, or a
#' meander across the page (a wave, a zigzag or a serpent), one stroke per
#' day. It returns the layout invisibly as a `snake_layout` object.
#'
#' The display encodes the timing of events, not their values. For a
#' continuous measurement through the day use [line_snake()]; for a sequence
#' of categorical states use [sequence_snake()]; for ratings collected at each
#' prompt use the `var`/`day` interface of [survey_snake()]. [facet_snake()]
#' draws one activity snake plot per group.
#'
#' @param data Events, in one of three forms:
#'   * a POSIXct vector of event times;
#'   * a data frame with a POSIXct `timestamp` or `start` column, and
#'     optionally an `end` column (POSIXct) or a `duration` column (minutes);
#'   * a data frame with columns `day` (day label), `start` (minutes after
#'     midnight, 0-1440) and `duration` (minutes; 0 for an instantaneous
#'     event).
#'
#'   Column names are matched without regard to case, and common variants
#'   such as `start_time`, `end_time` or `date` are recognised. Character
#'   timestamps are parsed. Days appear in order of first occurrence.
#' @param band_height,band_gap Height of each day band and gap between bands,
#'   in plot units (defaults 28 and 18).
#' @param day_start,day_end Time window of each band, in minutes after
#'   midnight (defaults 360, 6 AM, and 1440, midnight). When `data` is a
#'   POSIXct vector, or a data frame whose `timestamp` or `start` column is
#'   POSIXct, the window is widened to whole hours covering all events.
#' @param plot_width Length of each band in plot units (default 500; for the
#'   meanders, where it sets their height, 130 for the wave, 150 for the
#'   zigzag and 200 for the serpent).
#' @param band_color,event_color Colors of the bands and of the events
#'   (defaults `"#3d3d4a"` and `"#d4a843"`). A vector of colors is recycled
#'   over days.
#' @param arc_color Color of the U-turns (default `"#2a2a3a"`); not used by
#'   the spiral and the meanders, whose turns are part of the ribbon.
#' @param band_opacity,arc_opacity,event_opacity Opacities between 0 and 1
#'   (defaults 0.90, 0.85 and 0.85).
#' @param tick_width Minimum width of an event in plot units (default 1.5;
#'   3 for the spiral), which keeps instantaneous events visible.
#' @param show_grid Draw hourly gridlines (default `TRUE`).
#' @param show_total Append the day's total event duration to its label
#'   (default `TRUE`).
#' @param show_count Append the day's number of events to its label
#'   (default `FALSE`).
#' @param show_hour_labels Draw the hour axis (default `TRUE`).
#' @param show_arc_labels Print the clock time at each U-turn
#'   (default `TRUE`).
#' @param shadow Draw drop shadows (default `TRUE`).
#' @param grid_color Gridline color: an R color or a CSS-style
#'   `"rgba(r,g,b,a)"` string (default `"rgba(255,255,255,0.25)"`).
#' @param label_color,label_size Color and size multiplier of the day labels
#'   (defaults `"#cccccc"` and 0.85).
#' @param label_align Alignment of the day labels: `"left"` (default),
#'   `"right"`, or `"direction"` to follow each band's reading direction.
#' @param orientation `"horizontal"` (default) for bands running across the
#'   page, `"vertical"` for bands running down it, or `"spiral"` for one
#'   continuous ribbon wound outwards from the centre, one turn per day. In
#'   the spiral each day's time window fills a full turn, so a given clock
#'   time lies on the same spoke in every turn; the hours are marked round the
#'   outside like a clock face, day labels follow the ribbon from 12 o'clock,
#'   and the label at 12 o'clock gives the clock time where one day's window
#'   ends and the next begins (`"12AM | 6AM"`). The meanders draw one ribbon
#'   that travels across the page, each day running from the apex of one turn
#'   to the apex of the next, alternately down and up, with time running on
#'   through the turns; the hours are marked beside the first day and the
#'   clock time at each turn marks the change of day. `"wave"` has vertical
#'   strokes between half-turns (at the shortest `plot_width`,
#'   `pi * (band_height + band_gap) / 2`, the strokes vanish and the ribbon is
#'   a pure wave); `"zigzag"` has slanted strokes joined by rounded corners
#'   (`plot_width` must exceed `2 * (band_height + band_gap)`); `"serpent"`
#'   bends like a slithering snake, following the serpenoid curve of Hirose
#'   (1993) (`plot_width` must be long enough for its bends to stay apart; the
#'   error message gives the minimum). A `plot_width` too short for the shape
#'   raises an error of class `snakeplot_bad_input`. The vertical, spiral and
#'   meander layouts use other sizes and margins for those arguments left at
#'   their defaults (the spiral: `band_gap = 6`, `tick_width = 3`).
#' @param start_from Side on which the first band starts: `"left"` (default)
#'   or `"right"`. For the spiral, `"left"` winds clockwise and `"right"`
#'   anticlockwise; a meander starts on that side.
#' @param flow `"snake"` (default): bands alternate direction, so time runs
#'   on through each U-turn. `"natural"`: every band reads in the same
#'   direction. Not used by the spiral and the meanders, which are one
#'   continuous ribbon.
#' @param day_format [strftime()] format of day labels built from timestamps,
#'   such as `"%a"` or `"%d %b"`. `NULL` (default) uses `"%a"` for up to
#'   seven days and `"%Y-%m-%d"` otherwise.
#' @param legend Legend entries: a list of items, each a list with `label`
#'   and `color`, and optionally `type` (`"rect"`, the default, `"tick"` or
#'   `"gradient"`). `NULL` (default) draws no legend.
#' @param title Plot title, or `NULL` (default) for none.
#' @param margin Named numeric vector of `top`, `right`, `bottom` and `left`
#'   margins in plot units (default
#'   `c(top = 30, right = 10, bottom = 50, left = 80)`).
#' @param background Background color (default `"white"`).
#'
#' @return The plot is drawn on the current device. The function returns,
#'   invisibly, an object of class `snake_layout`: a list describing the drawn
#'   geometry, with `bands` (a data frame with one row per day band giving its
#'   index, position, and drawing and reading direction), `arcs` (a list with
#'   one element per U-turn, empty for the spiral and the meanders), `canvas`
#'   and `plot_area`
#'   (dimensions in plot units), `orientation`, `flow` and `params` (the
#'   sizes used). See [as.data.frame.snake_layout()] for the band table.
#'
#' @references
#' Hirose, S. (1993). *Biologically inspired robots: Snake-like locomotors
#' and manipulators*. Oxford University Press.
#'
#' @seealso [line_snake()] for a continuous value through the day;
#'   [sequence_snake()] for categorical states; [survey_snake()] for ratings
#'   at each prompt; [facet_snake()] for one panel per group.
#'
#' @examples
#' # One participant's 69 prompts over 14 days of experience sampling
#' beeps <- subset(ema_beeps, id == "xcVDLRQOwn", select = start_time)
#' activity_snake(beeps, show_total = FALSE, show_count = TRUE)
#'
#' # Sessions with durations: day, start (minutes after midnight), length
#' set.seed(1)
#' sessions <- data.frame(
#'   day      = rep(c("Mon", "Tue", "Wed", "Thu", "Fri"), each = 4),
#'   start    = round(runif(20, 420, 1260)),
#'   duration = round(runif(20, 20, 120))
#' )
#' activity_snake(sessions, event_color = "#E69F00", flow = "natural")
#'
#' # The same sessions as a spiral: one turn per day, read like a clock
#' activity_snake(sessions, event_color = "#E69F00", orientation = "spiral")
#'
#' # ... or as a meander, one stroke per day
#' activity_snake(sessions, event_color = "#E69F00", orientation = "wave")
#' activity_snake(sessions, event_color = "#E69F00", orientation = "serpent")
#'
#' @export
activity_snake <- function(data,
                           band_height    = 28,
                           band_gap       = 18,
                           day_start      = 360,
                           day_end        = 1440,
                           plot_width     = 500,
                           band_color     = "#3d3d4a",
                           event_color    = "#d4a843",
                           arc_color      = "#2a2a3a",
                           band_opacity   = 0.90,
                           arc_opacity    = 0.85,
                           event_opacity  = 0.85,
                           tick_width = 1.5,
                           show_grid      = TRUE,
                           show_total     = TRUE,
                           show_count     = FALSE,
                           show_hour_labels = TRUE,
                           show_arc_labels  = TRUE,
                           shadow         = TRUE,
                           grid_color     = "rgba(255,255,255,0.25)",
                           label_color    = "#cccccc",
                           label_size      = 0.85,
                           label_align    = "left",
                           orientation    = c("horizontal", "vertical",
                                              "spiral", "wave", "zigzag",
                                              "serpent"),
                           start_from     = c("left", "right"),
                           flow           = c("snake", "natural"),
                           day_format     = NULL,
                           legend         = NULL,
                           title          = NULL,
                           margin         = c(top = 30, right = 10,
                                              bottom = 50, left = 80),
                           background     = "white") {
  orientation <- match.arg(orientation)
  start_from  <- match.arg(start_from)
  flow        <- match.arg(flow)
  # Coerce bare POSIXct vector to data.frame
  data <- coerce_activity_input(data)

  # Auto-convert timestamps if present
  ts_data <- prepare_timestamps(data, day_format)
  if (!is.null(ts_data)) data <- ts_data
  # Timestamps in any accepted form (a vector, text, a renamed column), not
  # only a POSIXct column called timestamp or start.
  was_timestamps <- !is.null(ts_data)

  # Auto-adjust day_start/day_end to cover actual data when using timestamps
  if (was_timestamps && nrow(data) > 0L) {
    data_min <- floor(min(data$start, na.rm = TRUE) / 60) * 60
    data_max <- ceiling(max(data$start + data$duration, na.rm = TRUE) / 60) * 60
    day_start <- min(day_start, data_min)
    day_end   <- max(day_end, data_max)
  }

  # Validate
  data <- validate_activity_data(data)
  assert_positive(band_height, "band_height")
  assert_positive(band_gap, "band_gap")
  assert_positive(plot_width, "plot_width")
  stopifnot(day_start < day_end)

  # Events are drawn inside the window only: one that starts before
  # `day_start` would otherwise land on the previous day's band (or outside
  # the bands). Events wholly outside are left out, and the reader is told;
  # the others are cut at the window's edges.
  event_end <- data$start + data$duration
  outside <- !is.na(data$start) & (event_end < day_start | data$start > day_end)
  if (any(outside)) {
    message(sprintf(
      "Note: %d events outside the time window (day_start to day_end) not drawn",
      sum(outside)))
    data <- data[!outside, , drop = FALSE]
    event_end <- event_end[!outside]
  }
  data$start <- pmax(data$start, day_start)
  data$duration <- pmin(event_end, day_end) - data$start

  day_levels <- levels(data$day)
  n_days     <- length(day_levels)
  day_events <- split(data, data$day)

  # Defaults for the ribbon shapes; arguments the caller set are kept.
  # missing(), not a comparison with the default value: tick_width = 1.5
  # written out by the caller is a choice and is kept.
  default_margin <- missing(margin)
  default_gap <- missing(band_gap)
  default_width <- missing(plot_width)
  default_height <- missing(band_height)
  default_tick <- missing(tick_width)
  if (orientation == "spiral") {
    # Centred, so the wide left margin for day labels is not needed. Each
    # day shows twice across the diameter, so it needs a narrower gap and
    # wider ticks than a stack of bands to read at the same size.
    if (default_margin) margin <- c(top = 30, right = 20, bottom = 50, left = 20)
    if (default_gap) band_gap <- 6
    if (default_tick) tick_width <- 3
  }
  if (orientation %in% meander_shapes) {
    # Room for the hour axis beside the first band; bands about half as long
    # as a horizontal one.
    if (default_margin) margin <- meander_margin(start_from)
    if (default_width) plot_width <- meander_plot_width[[orientation]]
  }

  # Adjust defaults for vertical orientation
  if (orientation == "vertical") {
    if (default_margin) margin <- c(top = 55, right = 5, bottom = 5, left = 35)
    if (default_width) plot_width <- 120
    if (default_height) band_height <- 22
    if (default_gap) band_gap <- 8
  }

  # Room for the title, added after the defaults are settled (added before,
  # it made the vertical default margin look like the caller's own).
  if (!is.null(title)) margin["top"] <- margin["top"] + 18

  # Compute layout
  layout <- compute_snake_layout(n_days, band_height, band_gap,
                                 plot_width, margin,
                                 orientation = orientation,
                                 start_from = start_from,
                                 flow = flow)

  # Set up canvas
  op <- setup_canvas(layout, bg = background)
  on.exit(par(op), add = TRUE)

  # Title
  if (!is.null(title)) {
    text(layout$canvas$width / 2, 14, title,
         col = "#333333", cex = 1.1, font = 2)
  }

  # Day labels: the day name, then its event count and total duration
  totals <- if (show_total || show_count) {
    vapply(day_levels, function(dname) {
      ev <- day_events[[dname]]
      parts <- character(0)
      if (show_count) parts <- c(parts, sprintf("(%d)", nrow(ev)))
      if (show_total) {
        total_min <- sum(ev$duration, na.rm = TRUE)
        parts <- c(parts, format_duration(total_min))
      }
      paste(parts, collapse = " ")
    }, character(1))
  } else {
    NULL
  }

  if (is_ribbon_layout(layout)) {
    draw_activity_ribbon(
      layout, data, day_start = day_start, day_end = day_end,
      band_color = band_color, event_color = event_color,
      band_opacity = band_opacity, event_opacity = event_opacity,
      tick_width = tick_width, show_grid = show_grid, grid_color = grid_color,
      labels = if (is.null(totals)) day_levels else paste(day_levels, totals),
      label_color = label_color, label_size = label_size,
      show_hour_labels = show_hour_labels, show_arc_labels = show_arc_labels,
      shadow = shadow
    )
    if (!is.null(legend)) draw_snake_legend(layout, legend, cex = 0.75)
    return(invisible(layout))
  }

  # Shadows
  if (shadow) draw_shadows(layout)

  # Ribbon (bands + arcs + end caps)
  draw_ribbon(layout, band_colors = band_color, arc_color = arc_color,
              band_opacity = band_opacity, arc_opacity = arc_opacity)

  bands <- layout$bands
  vert <- orientation == "vertical"

  # Parse grid_color once
  gcol <- if (grepl("^rgba", grid_color)) parse_rgba(grid_color) else grid_color

  # Hour gridlines
  # (a window with no whole hour, 06:10 to 06:50, has no line to draw)
  hour_mins <- hour_marks(day_start, day_end, by = 60)
  if (show_grid && length(hour_mins)) {

    vapply(seq_len(n_days), function(k) {
      if (!vert) {
        x_pos <- time_to_x(hour_mins, day_start, day_end,
                            bands$x_left[k], bands$x_right[k],
                            bands$read_direction[k])
        segments(x_pos, bands$y_top[k], x_pos, bands$y_bottom[k],
                 col = gcol, lwd = 0.4)
      } else {
        y_pos <- time_to_y(hour_mins, day_start, day_end,
                            bands$y_top[k], bands$y_bottom[k],
                            bands$read_direction[k])
        segments(bands$x_left[k], y_pos, bands$x_right[k], y_pos,
                 col = gcol, lwd = 0.4)
      }
      NA
    }, logical(1))
  }

  # Event ticks/blocks
  ecols <- cycle_colors(event_color, n_days)
  day_span <- day_end - day_start

  vapply(seq_len(n_days), function(k) {
    dname  <- day_levels[k]
    events <- day_events[[dname]]
    if (is.null(events) || nrow(events) == 0L) return(NA)

    dir  <- bands$read_direction[k]
    ecol <- alpha_col(ecols[k], event_opacity)

    if (!vert) {
      xl <- bands$x_left[k]; xr <- bands$x_right[k]
      yt <- bands$y_top[k];  yb <- bands$y_bottom[k]
      pw <- xr - xl
      x_starts <- time_to_x(events$start, day_start, day_end, xl, xr, dir)
      widths <- pmax(tick_width, (events$duration / day_span) * pw)
      if (dir == "ltr") {
        x0 <- x_starts; x1 <- pmin(x_starts + widths, xr)
      } else {
        x0 <- pmax(x_starts - widths, xl); x1 <- x_starts
      }
      rect(x0, yt, x1, yb, col = ecol, border = NA)
    } else {
      xl <- bands$x_left[k]; xr <- bands$x_right[k]
      yt <- bands$y_top[k];  yb <- bands$y_bottom[k]
      ph <- yb - yt
      y_starts <- time_to_y(events$start, day_start, day_end, yt, yb, dir)
      heights <- pmax(tick_width, (events$duration / day_span) * ph)
      if (dir == "ttb") {
        y0 <- y_starts; y1 <- pmin(y_starts + heights, yb)
      } else {
        y0 <- pmax(y_starts - heights, yt); y1 <- y_starts
      }
      rect(xl, y0, xr, y1, col = ecol, border = NA)
    }
    NA
  }, logical(1))

  # Labels
  draw_band_labels(layout, day_levels, totals, col = label_color,
                   cex = label_size, align = label_align)

  # Arc labels
  if (show_arc_labels && length(layout$arcs) > 0L) {
    start_label <- minutes_to_label(day_start)
    end_label   <- minutes_to_label(day_end)

    if (flow == "natural") {
      # Natural: all bands same direction.
      # start_from="left": all LTR, right edge = day_end, left edge = day_start
      # start_from="right": all RTL, right edge = day_start, left edge = day_end
      right_is_end <- (start_from == "left")
      if (!vert) {
        lapply(layout$arcs, function(a) {
          lbl <- if (a$side == "right") {
            if (right_is_end) end_label else start_label
          } else {
            if (right_is_end) start_label else end_label
          }
          text(a$tip_x, a$tip_y, lbl, col = "#666666", cex = 0.55,
               adj = c(if (a$side == "right") 0 else 1, 0.5))
        })
      } else {
        bottom_is_end <- (start_from == "left")
        lapply(layout$arcs, function(a) {
          lbl <- if (a$side == "bottom") {
            if (bottom_is_end) end_label else start_label
          } else {
            if (bottom_is_end) start_label else end_label
          }
          adj_y <- if (a$side == "bottom") 0 else 1
          text(a$tip_x, a$tip_y, lbl, col = "#666666", cex = 0.55,
               adj = c(0.5, adj_y))
        })
      }
    } else {
      # Snake: arcs always represent midnight (day_end)
      if (!vert) {
        draw_arc_labels(layout, label = end_label, col = "#666666", cex = 0.55)
      } else {
        lapply(layout$arcs, function(a) {
          adj_y <- if (a$side == "bottom") 0 else 1
          text(a$tip_x, a$tip_y, end_label, col = "#666666", cex = 0.55,
               adj = c(0.5, adj_y))
        })
      }
    }
  }

  # Hour axis labels
  tick_hours <- hour_marks(day_start, day_end, by = 180)
  if (show_hour_labels && length(tick_hours)) {
    tick_labels <- minutes_to_label(tick_hours)

    if (!vert) {
      tick_x <- time_to_x(tick_hours, day_start, day_end,
                           layout$plot_area$x_left,
                           layout$plot_area$x_right, "ltr")
      names(tick_x) <- tick_labels
      draw_hour_labels(layout, tick_x, col = "#888888", cex = 0.7)
    } else {
      # Vertical: hour labels on the left side
      tick_y <- time_to_y(tick_hours, day_start, day_end,
                           layout$plot_area$y_top,
                           layout$plot_area$y_bottom, "ttb")
      x_pos <- layout$params$margin["left"] - 2
      text(rep(x_pos, length(tick_y)), tick_y, tick_labels,
           col = "#888888", cex = 0.6, adj = c(1, 0.5))
    }
  }

  # Legend
  if (!is.null(legend)) {
    draw_snake_legend(layout, legend, cex = 0.75)
  }

  invisible(layout)
}

#' Draw an activity snake plot on a spiral or wave layout
#'
#' One band per day along one continuous ribbon. On the spiral the day's
#' time window fills a full turn, so a given clock time lies on the same
#' spoke in every turn; the hours go round the outside like a clock face and
#' the clock time at 12 o'clock marks the seam where one day's window ends and
#' the next begins. On the wave each day is a stroke between two half-turns,
#' alternately down and up; the hours are marked beside the first stroke and
#' the clock time at each turn's apex marks the change of day.
#'
#' @param layout A spiral or wave `snake_layout`.
#' @param data Validated activity data (`day` factor, `start`, `duration`).
#' @param labels Character vector, one label per day.
#' @inheritParams activity_snake
#' @return `NULL`, invisibly; called for its drawing.
#' @noRd
draw_activity_ribbon <- function(layout, data, day_start, day_end,
                                 band_color, event_color, band_opacity,
                                 event_opacity, tick_width, show_grid,
                                 grid_color, labels, label_color, label_size,
                                 show_hour_labels, show_arc_labels, shadow) {
  n_days <- nrow(layout$bands)
  bh2 <- layout$params$band_height / 2
  span <- day_end - day_start

  if (shadow) draw_ribbon_shadow(layout)
  draw_ribbon_path(layout,
                   alpha_col(cycle_colors(band_color, n_days), band_opacity))

  if (show_grid) {
    gcol <- if (grepl("^rgba", grid_color)) parse_rgba(grid_color) else grid_color
    hour_u <- (hour_marks(day_start, day_end, by = 60) - day_start) / span
    grid_s <- as.vector(outer(hour_u, seq_len(n_days) - 1, `+`))
    draw_ribbon_cross(layout, grid_s, -bh2, bh2, col = gcol, lwd = 0.4)
  }

  sectors <- ribbon_event_sectors(layout, data, day_start, day_end,
                                  tick_width)
  ecols <- alpha_col(cycle_colors(event_color, n_days), event_opacity)
  draw_ribbon_sectors(layout, sectors$s0, sectors$s1, -bh2, bh2,
                      col = ecols[sectors$day])

  draw_ribbon_band_labels(layout, labels, col = label_color, cex = label_size)

  # Where one day's window ends and the next begins
  start_label <- minutes_to_label(day_start)
  end_label <- minutes_to_label(day_end)
  seam <- if (identical(start_label, end_label)) {
    start_label
  } else {
    paste(end_label, start_label, sep = " | ")
  }
  tick_hours <- hour_marks(day_start, day_end, by = 180)
  tick_u <- (tick_hours - day_start) / span

  if (layout$orientation == "spiral") {
    # Clock face; the seam label at 12 o'clock replaces the hour there.
    rim_u <- numeric(0)
    rim_labels <- character(0)
    if (show_hour_labels) {
      keep <- tick_u < 1 - sqrt(.Machine$double.eps)
      rim_u <- tick_u[keep]
      rim_labels <- minutes_to_label(tick_hours[keep])
    }
    if (show_arc_labels && n_days > 1L) {
      at_seam <- abs(rim_u) < sqrt(.Machine$double.eps)
      rim_labels <- c(rim_labels[!at_seam], seam)
      rim_u <- c(rim_u[!at_seam], 0)
    }
    draw_spiral_rim_labels(layout, rim_u, rim_labels, col = "#888888",
                           cex = 0.7)
  } else {
    if (show_hour_labels) {
      draw_meander_axis(layout, tick_u, minutes_to_label(tick_hours),
                     col = "#888888", cex = 0.7)
    }
    if (show_arc_labels && n_days > 1L) {
      draw_meander_apex_labels(layout, seq_len(n_days - 1L),
                               rep(seam, n_days - 1L), col = "#666666",
                               cex = 0.55)
    }
  }
  invisible(NULL)
}

#' Positions of activity events along a ribbon
#'
#' Each event becomes a section of the ribbon that starts at its start time,
#' is at least `tick_width` plot units long, and is clipped at the end of the
#' day's window.
#'
#' @param layout A spiral or wave `snake_layout`.
#' @param data Validated activity data (`day` factor, `start`, `duration`).
#' @inheritParams activity_snake
#' @return A data frame with one row per event: `day` (band number from 1),
#'   `s0` and `s1` (start and end position along the ribbon, in bands).
#' @noRd
ribbon_event_sectors <- function(layout, data, day_start, day_end,
                                 tick_width) {
  span <- day_end - day_start
  day <- as.integer(data$day)
  s0 <- day - 1 + (data$start - day_start) / span
  width <- pmax(data$duration / span,
                tick_width / ribbon_speed(layout, s0))
  data.frame(day = day, s0 = s0, s1 = pmin(s0 + width, day))
}
