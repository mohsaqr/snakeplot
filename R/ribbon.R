# Continuous ribbon layouts: spiral and wave ----------------------------------
#
# A ribbon layout draws the bands of a snake plot as one continuous ribbon
# with no separate U-turns. A point on the ribbon is addressed by `s`, the
# distance travelled along it in bands (band k, 0-based, covers s in
# [k, k + 1]), and `offset`, the distance from the ribbon's centre line.
#
# * spiral: an Archimedean spiral, one turn per band. Every turn spans the
#   same angle, so the same position lies on the same spoke in every turn.
#   `offset` is radial (positive outwards).
# * meanders, travelling across the page, each band running from the apex
#   of one turn to the apex of the next, alternately down and up:
#   - wave: vertical strokes between semicircular half-turns;
#   - zigzag: slanted strokes joined by rounded corners;
#   - serpent: the serpenoid curve of a slithering snake (Hirose, 1993).
#   `offset` is along the normal to the left of the direction of travel.
#
# `ribbon_xy()` is the only function that knows the shape; everything else
# draws through it.

# ---- Layouts -----------------------------------------------------------------

#' Compute spiral layout geometry
#'
#' @param n_bands Integer, number of turns.
#' @param band_height Numeric, radial thickness of the ribbon.
#' @param band_gap Numeric, radial gap between consecutive turns.
#' @param plot_width Numeric, circumference of the innermost turn's centre
#'   line, so that the first turn is as long as a band of the snake layout.
#' @param margin Named numeric vector with top, right, bottom, left margins.
#' @param start_from `"left"` winds clockwise, `"right"` anticlockwise.
#' @param flow Stored for reference; a spiral has no U-turns, so every turn
#'   reads in the same rotational direction.
#' @return A `snake_layout` with `orientation = "spiral"`: `bands` has one
#'   row per turn (`i`, `r_start`, `r_end`, `theta_start`, `theta_end`,
#'   `direction`, `read_direction`), `arcs` is empty, and `params` holds the
#'   centre (`cx`, `cy`), `r0`, `pitch`, `sign`, `r_max` and `r_rim`.
#' @noRd
compute_spiral_layout <- function(n_bands, band_height = 28, band_gap = 18,
                                  plot_width = 500,
                                  margin = c(top = 30, right = 20,
                                             bottom = 50, left = 20),
                                  start_from = c("left", "right"),
                                  flow = c("snake", "natural")) {
  start_from <- match.arg(start_from)
  flow <- match.arg(flow)
  check_ribbon_sizes(n_bands, band_height, band_gap, plot_width)

  pitch <- band_height + band_gap
  # Centre-line radius at the start; never so small that the first turn
  # overlaps itself across the centre.
  r0 <- max(plot_width / (2 * pi), pitch)
  r_max <- r0 + n_bands * pitch + band_height / 2
  rim_pad <- 10
  label_room <- 45
  r_rim <- r_max + rim_pad
  r_canvas <- r_rim + label_room

  cx <- unname(margin["left"]) + r_canvas
  cy <- unname(margin["top"]) + r_canvas
  canvas_w <- unname(margin["left"] + margin["right"]) + 2 * r_canvas
  canvas_h <- unname(margin["top"] + margin["bottom"]) + 2 * r_canvas

  turn_dir <- if (start_from == "left") "cw" else "ccw"
  i <- seq_len(n_bands) - 1L
  bands <- data.frame(
    i              = i,
    r_start        = r0 + i * pitch,
    r_end          = r0 + (i + 1L) * pitch,
    theta_start    = 2 * pi * i,
    theta_end      = 2 * pi * (i + 1L),
    direction      = turn_dir,
    read_direction = turn_dir,
    stringsAsFactors = FALSE
  )

  structure(
    list(
      bands       = bands,
      arcs        = list(),
      canvas      = list(width = canvas_w, height = canvas_h),
      plot_area   = list(cx = cx, cy = cy, r_min = r0 - band_height / 2,
                         r_max = r_max),
      orientation = "spiral",
      flow        = flow,
      params      = list(band_height = band_height, band_gap = band_gap,
                         plot_width = plot_width, margin = margin,
                         cx = cx, cy = cy, r0 = r0, pitch = pitch,
                         sign = if (turn_dir == "cw") 1 else -1,
                         r_max = r_max, r_rim = r_rim)
    ),
    class = "snake_layout"
  )
}

#' Compute wave layout geometry
#'
#' Each band is a quarter turn, a vertical stroke and a quarter turn, so that
#' consecutive bands meet at the apex of a half-turn. The turns have centre
#' line radius `(band_height + band_gap) / 2`, as the U-turns of the snake
#' layout do; the ribbon starts and ends with a hook.
#'
#' @param n_bands Integer, number of bands (strokes).
#' @param band_height Numeric, thickness of the ribbon.
#' @param band_gap Numeric, gap between neighbouring strokes.
#' @param plot_width Numeric, length of each band along the ribbon's centre
#'   line (stroke plus two quarter turns); at its minimum, half a turn, the
#'   strokes vanish and the ribbon is a pure wave.
#' @param margin Named numeric vector with top, right, bottom, left margins.
#' @param start_from `"left"`: the first stroke is on the left; `"right"`:
#'   on the right.
#' @param flow Stored for reference; a wave has no separate U-turns, so the
#'   strokes alternate down and up.
#' @return A `snake_layout` with `orientation = "wave"`: `bands` has one row
#'   per stroke (`i`, `x_center`, `y_top`, `y_bottom`, `direction`,
#'   `read_direction`), `arcs` is empty, and `params` holds `pitch`,
#'   `turn_r`, `stroke`, `x0`, `y_top`, `y_bottom`, `x_mid` and `mirror`.
#' @section Conditions:
#'   `snakeplot_bad_input` when `plot_width` is shorter than half a turn.
#' @noRd
compute_wave_layout <- function(n_bands, band_height = 28, band_gap = 18,
                                plot_width = 130,
                                margin = c(top = 30, right = 20,
                                           bottom = 50, left = 60),
                                start_from = c("left", "right"),
                                flow = c("snake", "natural")) {
  start_from <- match.arg(start_from)
  flow <- match.arg(flow)
  check_ribbon_sizes(n_bands, band_height, band_gap, plot_width)

  pitch <- band_height + band_gap
  turn_r <- pitch / 2
  turn_length <- pi * turn_r
  stroke <- plot_width - turn_length
  if (stroke < -sqrt(.Machine$double.eps)) {
    stop(errorCondition(
      sprintf(paste("For `orientation = \"wave\"`, `plot_width` must be at",
                    "least %.1f, half a turn of radius (band_height +",
                    "band_gap) / 2; got %s."),
              turn_length, format(plot_width)),
      class = "snakeplot_bad_input", call = NULL
    ))
  }
  stroke <- max(stroke, 0)

  bh2 <- band_height / 2
  apex_room <- 16
  reach <- turn_r + bh2
  x0 <- unname(margin["left"]) + reach
  y_top <- unname(margin["top"]) + apex_room + reach
  y_bottom <- y_top + stroke
  canvas_w <- unname(margin["left"] + margin["right"]) +
    (n_bands - 1L) * pitch + 2 * reach
  canvas_h <- unname(margin["top"] + margin["bottom"]) + 2 * apex_room +
    stroke + 2 * reach

  i <- seq_len(n_bands) - 1L
  mirror <- start_from == "right"
  x_mid <- x0 + (n_bands - 1L) * pitch / 2
  x_center <- x0 + i * pitch
  if (mirror) x_center <- 2 * x_mid - x_center
  direction <- ifelse(i %% 2L == 0L, "ttb", "btt")
  bands <- data.frame(
    i              = i,
    x_center       = x_center,
    y_top          = y_top,
    y_bottom       = y_bottom,
    direction      = direction,
    read_direction = direction,
    stringsAsFactors = FALSE
  )

  finish_meander(structure(
    list(
      bands       = bands,
      arcs        = list(),
      canvas      = list(width = canvas_w, height = canvas_h),
      plot_area   = list(y_top = y_top, y_bottom = y_bottom),
      orientation = "wave",
      flow        = flow,
      params      = list(band_height = band_height, band_gap = band_gap,
                         plot_width = plot_width, margin = margin,
                         pitch = pitch, turn_r = turn_r, stroke = stroke,
                         x0 = x0, y_top = y_top, y_bottom = y_bottom,
                         x_mid = x_mid, mirror = mirror,
                         lead_in = (turn_length / 2 + 6) / plot_width)
    ),
    class = "snake_layout"
  ))
}

#' Compute zigzag layout geometry
#'
#' Straight slanted strokes joined by rounded corners (fillets) of radius
#' `(band_height + band_gap) / 2`. Each band advances two pitches across the
#' page, which keeps the strokes straight at any height; its length along the
#' centre line is `plot_width`, from which the height of the strokes is
#' solved. The ribbon starts and ends with half a corner.
#'
#' @inheritParams compute_wave_layout
#' @param plot_width Numeric, length of each band along the centre line;
#'   must exceed the band's advance, `2 * (band_height + band_gap)`.
#' @return A `snake_layout` with `orientation = "zigzag"`; `bands` as for the
#'   wave (`x_center` is the middle of the stroke), and `params` holding the
#'   corner radius `turn_r`, the advance `advance`, stroke height `height`,
#'   slant `beta` (from the vertical) and `tangent` (corner set-back).
#' @section Conditions:
#'   `snakeplot_bad_input` when `plot_width` is too short.
#' @noRd
compute_zigzag_layout <- function(n_bands, band_height = 28, band_gap = 18,
                                  plot_width = 150,
                                  margin = c(top = 30, right = 20,
                                             bottom = 50, left = 60),
                                  start_from = c("left", "right"),
                                  flow = c("snake", "natural")) {
  start_from <- match.arg(start_from)
  flow <- match.arg(flow)
  check_ribbon_sizes(n_bands, band_height, band_gap, plot_width)

  pitch <- band_height + band_gap
  turn_r <- pitch / 2
  advance <- 2 * pitch
  if (plot_width <= advance) {
    stop(errorCondition(
      sprintf(paste("For `orientation = \"zigzag\"`, `plot_width` must be",
                    "greater than %.1f, the band's advance across the page",
                    "(2 * (band_height + band_gap)); got %s."),
              advance, format(plot_width)),
      class = "snakeplot_bad_input", call = NULL
    ))
  }
  # Length of a band (corner midpoint to corner midpoint) for stroke height h
  band_length <- function(h) {
    beta <- atan2(advance, h)
    sqrt(advance^2 + h^2) - 2 * turn_r / tan(beta) + turn_r * (pi - 2 * beta)
  }
  height <- stats::uniroot(function(h) band_length(h) - plot_width,
                           lower = 1e-9, upper = 4 * plot_width,
                           tol = 1e-10)$root
  beta <- atan2(advance, height)
  setback <- turn_r / sin(beta) - turn_r

  bh2 <- band_height / 2
  apex_room <- 16
  x0 <- unname(margin["left"]) + bh2
  y_top <- unname(margin["top"]) + apex_room + bh2
  y_bottom <- y_top + height - 2 * setback
  canvas_w <- unname(margin["left"] + margin["right"]) + n_bands * advance +
    band_height
  canvas_h <- unname(margin["top"] + margin["bottom"]) + 2 * apex_room +
    (y_bottom - y_top) + band_height

  i <- seq_len(n_bands) - 1L
  mirror <- start_from == "right"
  x_mid <- x0 + n_bands * advance / 2
  x_center <- x0 + (i + 0.5) * advance
  if (mirror) x_center <- 2 * x_mid - x_center
  direction <- ifelse(i %% 2L == 0L, "ttb", "btt")

  finish_meander(structure(
    list(
      bands = data.frame(i = i, x_center = x_center, y_top = y_top,
                         y_bottom = y_bottom, direction = direction,
                         read_direction = direction,
                         stringsAsFactors = FALSE),
      arcs        = list(),
      canvas      = list(width = canvas_w, height = canvas_h),
      plot_area   = list(y_top = y_top, y_bottom = y_bottom),
      orientation = "zigzag",
      flow        = flow,
      params      = list(band_height = band_height, band_gap = band_gap,
                         plot_width = plot_width, margin = margin,
                         pitch = pitch, turn_r = turn_r, advance = advance,
                         height = height, beta = beta,
                         tangent = turn_r / tan(beta),
                         vertex_top = y_top - setback,
                         x0 = x0, y_top = y_top, y_bottom = y_bottom,
                         x_mid = x_mid, mirror = mirror,
                         lead_in = (turn_r * (pi / 2 - beta) + 6) /
                           plot_width)
    ),
    class = "snake_layout"
  ))
}

#' Fixed bend of the serpent: maximum heading of the serpenoid, in radians
#'
#' 1.5 rad (about 86 degrees): each bend turns almost upright, like a
#' slithering snake, without folding back over itself.
#' @noRd
serpent_alpha <- 1.5

#' One band of the serpenoid curve, sampled at unit length
#'
#' Heading `alpha * sin(pi * a)` for `a` in `[0, 1]`, integrated with the
#' trapezoidal rule.
#' @return Data frame with `a`, `x`, `y`.
#' @noRd
serpenoid_band <- function(alpha = serpent_alpha, n_pts = 4001L) {
  a <- seq(0, 1, length.out = n_pts)
  heading <- alpha * sin(pi * a)
  step <- diff(a)
  trapezoid <- function(v) c(0, cumsum((v[-1L] + v[-n_pts]) / 2 * step))
  data.frame(a = a, x = trapezoid(cos(heading)), y = trapezoid(sin(heading)))
}

#' Smallest band length at which the serpent's ribbon keeps clear of itself
#'
#' Both limits scale with the band length `L`: the tightest bend has radius
#' `L / (alpha * pi)`, which must exceed half the ribbon, and points of the
#' centre line more than half a band apart along it must stay at least one
#' pitch apart, so that neighbouring bends leave `band_gap` between them.
#' @noRd
serpent_min_length <- function(band_height, band_gap, alpha = serpent_alpha) {
  unit <- serpenoid_band(alpha, n_pts = 301L)
  advance <- unit$x[nrow(unit)]
  depth <- unit$y[nrow(unit)]
  # Three consecutive bands of the unit-length curve
  x <- c(unit$x, advance + unit$x, 2 * advance + unit$x)
  y <- c(unit$y, depth - unit$y, unit$y)
  a <- c(unit$a, 1 + unit$a, 2 + unit$a)
  apart <- abs(outer(a, a, `-`)) >= 0.5
  dist <- sqrt(outer(x, x, `-`)^2 + outer(y, y, `-`)^2)
  clearance <- min(dist[apart])
  max((band_height + band_gap) / clearance,
      alpha * pi * band_height / 2 * 1.05)
}

#' Compute serpent layout geometry
#'
#' The serpenoid curve (Hirose, 1993): the heading swings as
#' `alpha * sin(pi * a / L)` along each band of length `L = plot_width`,
#' so each band runs from the apex of one bend to the apex of the next and
#' the bends fold slightly back, like a slithering snake.
#'
#' @inheritParams compute_wave_layout
#' @param plot_width Numeric, length of each band along the centre line.
#' @return A `snake_layout` with `orientation = "serpent"`; `bands` as for
#'   the wave, and `params` holding the band table `curve` (unit length),
#'   `alpha`, `advance` and `depth`.
#' @section Conditions:
#'   `snakeplot_bad_input` when `plot_width` is so short that the ribbon
#'   would overlap itself.
#' @noRd
compute_serpent_layout <- function(n_bands, band_height = 28, band_gap = 18,
                                   plot_width = 200,
                                   margin = c(top = 30, right = 20,
                                              bottom = 50, left = 60),
                                   start_from = c("left", "right"),
                                   flow = c("snake", "natural")) {
  start_from <- match.arg(start_from)
  flow <- match.arg(flow)
  check_ribbon_sizes(n_bands, band_height, band_gap, plot_width)

  min_length <- serpent_min_length(band_height, band_gap)
  if (plot_width < min_length) {
    stop(errorCondition(
      sprintf(paste("For `orientation = \"serpent\"`, `plot_width` must be",
                    "at least %.1f for these band_height and band_gap, or",
                    "the ribbon overlaps itself; got %s."),
              min_length, format(plot_width)),
      class = "snakeplot_bad_input", call = NULL
    ))
  }
  curve <- serpenoid_band()
  advance <- plot_width * curve$x[nrow(curve)]
  depth <- plot_width * curve$y[nrow(curve)]
  # The bends fold back past their start: room on both sides
  fold_back <- -plot_width * min(curve$x)
  fold_on <- plot_width * max(curve$x) - advance

  bh2 <- band_height / 2
  apex_room <- 16
  x0 <- unname(margin["left"]) + bh2 + fold_back
  y_top <- unname(margin["top"]) + apex_room + bh2
  y_bottom <- y_top + depth
  span <- (n_bands - 1L) * advance + fold_back + plot_width * max(curve$x)
  canvas_w <- unname(margin["left"] + margin["right"]) + span + band_height
  canvas_h <- unname(margin["top"] + margin["bottom"]) + 2 * apex_room +
    depth + band_height

  i <- seq_len(n_bands) - 1L
  mirror <- start_from == "right"
  x_mid <- x0 - fold_back + span / 2
  x_center <- x0 + (i + 0.5) * advance
  if (mirror) x_center <- 2 * x_mid - x_center
  direction <- ifelse(i %% 2L == 0L, "ttb", "btt")

  finish_meander(structure(
    list(
      bands = data.frame(i = i, x_center = x_center, y_top = y_top,
                         y_bottom = y_bottom, direction = direction,
                         read_direction = direction,
                         stringsAsFactors = FALSE),
      arcs        = list(),
      canvas      = list(width = canvas_w, height = canvas_h),
      plot_area   = list(y_top = y_top, y_bottom = y_bottom),
      orientation = "serpent",
      flow        = flow,
      params      = list(band_height = band_height, band_gap = band_gap,
                         plot_width = plot_width, margin = margin,
                         pitch = band_height + band_gap,
                         alpha = serpent_alpha, curve = curve,
                         advance = advance, depth = depth, x0 = x0,
                         y_top = y_top, y_bottom = y_bottom, x_mid = x_mid,
                         mirror = mirror, fold_on = fold_on, lead_in = 0.2)
    ),
    class = "snake_layout"
  ))
}

#' Add the meander's axis position: beside the first band, on its outer side
#' @noRd
finish_meander <- function(layout) {
  p <- layout$params
  first <- ribbon_xy(layout, seq(0, 1, length.out = 401))
  room <- p$band_height / 2 + 6
  if (isTRUE(p$mirror)) {
    layout$params$axis_x <- max(first$x) + room
    layout$params$axis_adj <- 0
  } else {
    layout$params$axis_x <- min(first$x) - room
    layout$params$axis_adj <- 1
  }
  layout
}

#' Validate the sizes shared by the ribbon layouts
#' @noRd
check_ribbon_sizes <- function(n_bands, band_height, band_gap, plot_width) {
  stopifnot(
    "`n_bands` must be a single integer >= 1" =
      length(n_bands) == 1L && is.finite(n_bands) && n_bands >= 1,
    "`band_height` must be positive" = band_height > 0,
    "`band_gap` must be positive" = band_gap > 0,
    "`plot_width` must be positive" = plot_width > 0
  )
  invisible(TRUE)
}

#' Is this a continuous ribbon layout?
#' @noRd
is_ribbon_layout <- function(layout) {
  layout$orientation %in% c("spiral", meander_shapes)
}

#' The ribbon shapes that travel across the page
#' @noRd
meander_shapes <- c("wave", "zigzag", "serpent")

#' Default margins of the meanders: room for the axis beside the first band
#' @noRd
meander_margin <- function(start_from) {
  if (start_from == "left") {
    c(top = 30, right = 20, bottom = 50, left = 60)
  } else {
    c(top = 30, right = 60, bottom = 50, left = 20)
  }
}

#' Default band length of each meander when `plot_width` is left at 500
#' @noRd
meander_plot_width <- c(wave = 130, zigzag = 150, serpent = 200)

# ---- Geometry ----------------------------------------------------------------

#' Map ribbon coordinates to canvas coordinates
#'
#' @param layout A spiral or wave `snake_layout`.
#' @param s Numeric vector, position along the ribbon in bands.
#' @param offset Numeric vector, distance from the centre line.
#' @return List with `x`, `y` and the unit tangent `tx`, `ty` (direction of
#'   travel, canvas coordinates with y pointing down).
#' @noRd
ribbon_xy <- function(layout, s, offset = 0) {
  switch(layout$orientation,
    spiral  = spiral_xy(layout, s, offset),
    wave    = wave_xy(layout, s, offset),
    zigzag  = zigzag_xy(layout, s, offset),
    serpent = serpent_xy(layout, s, offset),
    stop("not a ribbon layout", call. = FALSE)
  )
}

#' Spiral geometry for `ribbon_xy()`
#'
#' Also returns `phi`, the screen angle clockwise from 12 o'clock (negative
#' for an anticlockwise spiral).
#' @noRd
spiral_xy <- function(layout, s, offset = 0) {
  p <- layout$params
  r <- p$r0 + p$pitch * s
  phi <- p$sign * 2 * pi * s
  turn_rate <- p$sign * 2 * pi
  # The canvas y axis points down, so 12 o'clock is cy - r.
  dx <- p$pitch * sin(phi) + r * cos(phi) * turn_rate
  dy <- -p$pitch * cos(phi) + r * sin(phi) * turn_rate
  len <- sqrt(dx^2 + dy^2)
  r_off <- r + offset
  list(x = p$cx + r_off * sin(phi), y = p$cy - r_off * cos(phi),
       tx = dx / len, ty = dy / len, phi = phi)
}

#' Wave geometry for `ribbon_xy()`
#'
#' Positions outside `[0, n_bands]` are clamped to the ends of the ribbon.
#' @noRd
wave_xy <- function(layout, s, offset = 0) {
  p <- layout$params
  n <- nrow(layout$bands)
  s <- pmin(pmax(s, 0), n)
  k <- pmin(floor(s), n - 1)
  a <- (s - k) * p$plot_width
  r <- p$turn_r
  quarter <- pi * r / 2
  xk <- p$x0 + k * p$pitch

  # A downward band: quarter turn into the stroke, stroke, quarter turn out.
  into <- a < quarter
  out <- a > quarter + p$stroke
  psi_in <- a / r
  psi_out <- (a - quarter - p$stroke) / r
  x <- ifelse(into, xk - r + r * sin(psi_in),
         ifelse(out, xk + r - r * cos(psi_out), xk))
  y <- ifelse(into, p$y_top - r * cos(psi_in),
         ifelse(out, p$y_bottom + r * sin(psi_out),
                p$y_top + (a - quarter)))
  tx <- ifelse(into, cos(psi_in), ifelse(out, sin(psi_out), 0))
  ty <- ifelse(into, sin(psi_in), ifelse(out, cos(psi_out), 1))

  # Odd bands run upwards: the mirror image about the middle of the strokes.
  up <- k %% 2 == 1
  y <- ifelse(up, p$y_top + p$y_bottom - y, y)
  ty <- ifelse(up, -ty, ty)
  if (isTRUE(p$mirror)) {
    x <- 2 * p$x_mid - x
    tx <- -tx
  }
  # Offset along the normal to the left of travel
  list(x = x - offset * ty, y = y + offset * tx, tx = tx, ty = ty)
}

#' Zigzag geometry for `ribbon_xy()`
#'
#' A downward band: half a corner from its apex, the slanted stroke, half a
#' corner into the next apex; odd bands are its mirror image about the middle
#' of the strokes. Positions outside `[0, n_bands]` are clamped.
#' @noRd
zigzag_xy <- function(layout, s, offset = 0) {
  p <- layout$params
  n <- nrow(layout$bands)
  s <- pmin(pmax(s, 0), n)
  k <- pmin(floor(s), n - 1)
  a <- (s - k) * p$plot_width
  r <- p$turn_r
  beta <- p$beta
  half_corner <- r * (pi / 2 - beta)
  stroke <- p$plot_width - 2 * half_corner
  xk <- p$x0 + k * p$advance
  top_centre <- p$vertex_top + r / sin(beta)
  bottom_centre <- p$vertex_top + p$height - r / sin(beta)

  into <- a < half_corner
  out <- a > half_corner + stroke
  psi <- a / r
  chi <- (a - p$plot_width) / r
  along <- a - half_corner
  x <- ifelse(into, xk + r * sin(psi),
         ifelse(out, xk + p$advance + r * sin(chi),
                xk + r * cos(beta) + sin(beta) * along))
  y <- ifelse(into, top_centre - r * cos(psi),
         ifelse(out, bottom_centre + r * cos(chi),
                top_centre - r * sin(beta) + cos(beta) * along))
  tx <- ifelse(into, cos(psi), ifelse(out, cos(chi), sin(beta)))
  ty <- ifelse(into, sin(psi), ifelse(out, -sin(chi), cos(beta)))

  up <- k %% 2 == 1
  y <- ifelse(up, p$y_top + p$y_bottom - y, y)
  ty <- ifelse(up, -ty, ty)
  if (isTRUE(p$mirror)) {
    x <- 2 * p$x_mid - x
    tx <- -tx
  }
  list(x = x - offset * ty, y = y + offset * tx, tx = tx, ty = ty)
}

#' Serpent geometry for `ribbon_xy()`
#'
#' Interpolates the unit-length serpenoid band; the tangent is exact,
#' `(cos(theta), sin(theta))` with `theta = alpha * sin(pi * a)`. Odd bands
#' are mirror images; positions outside `[0, n_bands]` are clamped.
#' @noRd
serpent_xy <- function(layout, s, offset = 0) {
  p <- layout$params
  n <- nrow(layout$bands)
  s <- pmin(pmax(s, 0), n)
  k <- pmin(floor(s), n - 1)
  a <- s - k
  curve <- p$curve
  x <- p$x0 + k * p$advance +
    p$plot_width * stats::approx(curve$a, curve$x, a)$y
  y_band <- p$plot_width * stats::approx(curve$a, curve$y, a)$y
  heading <- p$alpha * sin(pi * a)
  tx <- cos(heading)
  ty <- sin(heading)
  up <- k %% 2 == 1
  y <- p$y_top + ifelse(up, p$depth - y_band, y_band)
  ty <- ifelse(up, -ty, ty)
  if (isTRUE(p$mirror)) {
    x <- 2 * p$x_mid - x
    tx <- -tx
  }
  list(x = x - offset * ty, y = y + offset * tx, tx = tx, ty = ty)
}

#' Length of ribbon per unit of `s`, at a given offset
#'
#' @param layout A ribbon `snake_layout`.
#' @param s Numeric vector of positions.
#' @param offset Numeric scalar.
#' @return Numeric vector, plot units per band.
#' @noRd
ribbon_speed <- function(layout, s, offset = 0) {
  n <- nrow(layout$bands)
  eps <- 1e-5
  lo <- pmax(s - eps, 0)
  hi <- pmin(s + eps, n)
  a <- ribbon_xy(layout, lo, offset)
  b <- ribbon_xy(layout, hi, offset)
  sqrt((b$x - a$x)^2 + (b$y - a$y)^2) / (hi - lo)
}

#' Polygon for the ribbon section between two positions and two offsets
#'
#' @param layout A ribbon `snake_layout`.
#' @param s0,s1 Numeric scalars, start and end positions in bands.
#' @param o0,o1 Numeric scalars, the two offsets bounding the section.
#' @param pts_per_band Integer, curve resolution.
#' @return List with `x`, `y` of a closed polygon.
#' @noRd
ribbon_sector_polygon <- function(layout, s0, s1, o0, o1,
                                  pts_per_band = 240L) {
  n_pts <- max(2L, ceiling(abs(s1 - s0) * pts_per_band) + 1L)
  s <- seq(s0, s1, length.out = n_pts)
  side1 <- ribbon_xy(layout, s, o1)
  side0 <- ribbon_xy(layout, rev(s), o0)
  list(x = c(side1$x, side0$x), y = c(side1$y, side0$y))
}

#' Semicircular cap at an end of the ribbon
#'
#' @param layout A ribbon `snake_layout`.
#' @param s Numeric scalar, the end position (0 or the number of bands).
#' @param outward_sign `-1` for a cap pointing back from the start, `1` for
#'   a cap pointing on from the end.
#' @param n_pts Integer, number of points.
#' @return List with `x`, `y`.
#' @noRd
ribbon_cap_polygon <- function(layout, s, outward_sign, n_pts = 40L) {
  bh2 <- layout$params$band_height / 2
  centre <- ribbon_xy(layout, s)
  tx <- outward_sign * centre$tx
  ty <- outward_sign * centre$ty
  # Half circle on the side the tangent points to.
  a <- seq(-pi / 2, pi / 2, length.out = n_pts)
  list(x = centre$x + bh2 * (cos(a) * tx - sin(a) * ty),
       y = centre$y + bh2 * (sin(a) * tx + cos(a) * ty))
}

# ---- Drawing -----------------------------------------------------------------

#' Fill ribbon sections, one polygon per section
#'
#' @param layout A ribbon `snake_layout`.
#' @param s0,s1 Numeric vectors of section starts and ends.
#' @param o0,o1 Numeric vectors (recycled) of the bounding offsets.
#' @param col Fill colours (recycled).
#' @param border Border colour.
#' @noRd
draw_ribbon_sectors <- function(layout, s0, s1, o0, o1, col, border = NA) {
  n <- length(s0)
  if (n == 0L) return(invisible(NULL))
  o0 <- rep_len(o0, n)
  o1 <- rep_len(o1, n)
  col <- rep_len(col, n)
  lapply(seq_len(n), function(j) {
    pts <- ribbon_sector_polygon(layout, s0[j], s1[j], o0[j], o1[j])
    polygon(pts$x, pts$y, col = col[j], border = border)
  })
  invisible(NULL)
}

#' Draw the two end caps of the ribbon
#'
#' @param layout A ribbon `snake_layout`.
#' @param first_col,last_col Colours of the start and end caps.
#' @noRd
draw_ribbon_caps <- function(layout, first_col, last_col) {
  n <- nrow(layout$bands)
  cap1 <- ribbon_cap_polygon(layout, 0, -1)
  polygon(cap1$x, cap1$y, col = first_col, border = NA)
  cap2 <- ribbon_cap_polygon(layout, n, 1)
  polygon(cap2$x, cap2$y, col = last_col, border = NA)
  invisible(NULL)
}

#' Draw the whole ribbon, one section per band, with end caps
#'
#' @param layout A ribbon `snake_layout`.
#' @param band_colors Colours recycled over bands (already with alpha).
#' @noRd
draw_ribbon_path <- function(layout, band_colors) {
  n <- nrow(layout$bands)
  bh2 <- layout$params$band_height / 2
  cols <- rep_len(band_colors, n)
  draw_ribbon_sectors(layout, s0 = seq_len(n) - 1, s1 = seq_len(n),
                      o0 = -bh2, o1 = bh2, col = cols)
  draw_ribbon_caps(layout, cols[1L], cols[n])
}

#' Draw a drop shadow behind the ribbon
#'
#' @param layout A ribbon `snake_layout`.
#' @param shadow_color,shadow_opacity Shadow colour and opacity.
#' @param offset Numeric `c(dx, dy)`.
#' @noRd
draw_ribbon_shadow <- function(layout, shadow_color = "#adb5bd",
                               shadow_opacity = 0.12, offset = c(3, 3)) {
  n <- nrow(layout$bands)
  bh2 <- layout$params$band_height / 2
  pts <- ribbon_sector_polygon(layout, 0, n, -bh2, bh2)
  polygon(pts$x + offset[1L], pts$y + offset[2L],
          col = alpha_col(shadow_color, shadow_opacity), border = NA)
  invisible(NULL)
}

#' Draw segments across the ribbon, perpendicular to it
#'
#' @param layout A ribbon `snake_layout`.
#' @param s Numeric vector of positions.
#' @param o0,o1 Offsets where each segment starts and ends.
#' @param col,lwd Line colour and width.
#' @noRd
draw_ribbon_cross <- function(layout, s, o0, o1, col, lwd = 0.5) {
  if (length(s) == 0L) return(invisible(NULL))
  p0 <- ribbon_xy(layout, s, o0)
  p1 <- ribbon_xy(layout, s, o1)
  segments(p0$x, p0$y, p1$x, p1$y, col = col, lwd = lwd)
  invisible(NULL)
}

# ---- Text --------------------------------------------------------------------

#' Text rotation along the ribbon
#'
#' @param tx,ty Unit tangent in canvas coordinates (y pointing down).
#' @param upright Turn text that would read upside down by 180 degrees.
#' @return Numeric vector of `srt` values in degrees.
#' @noRd
ribbon_srt <- function(tx, ty, upright = TRUE) {
  srt <- (atan2(-ty, tx) * 180 / pi) %% 360
  if (upright) srt <- ifelse(srt > 90 & srt < 270, srt - 180, srt)
  srt
}

#' Shrink a text size so that a line of text fits a given room
#'
#' @param cex Requested text size.
#' @param room Available height in plot units.
#' @return The smaller of `cex` and the size that fits.
#' @noRd
ribbon_fit_cex <- function(cex, room) {
  # abs(): the canvas's y axis points down, where strheight() is negative
  h <- abs(strheight("Mg", cex = cex))
  if (h > room) cex * room / h else cex
}

#' Draw short text at positions along the ribbon
#'
#' Each label is straight, tangent to the ribbon and turned the right way up.
#'
#' @param layout A ribbon `snake_layout`.
#' @param s,offset Numeric vectors of positions and offsets.
#' @param labels Character vector.
#' @param cex,col,font Text settings (recycled).
#' @noRd
draw_ribbon_text <- function(layout, s, offset, labels, cex, col, font = 1) {
  n <- length(labels)
  if (n == 0L) return(invisible(NULL))
  pts <- ribbon_xy(layout, s, offset)
  srt <- ribbon_srt(pts$tx, pts$ty)
  cex <- rep_len(cex, n)
  col <- rep_len(col, n)
  font <- rep_len(font, n)
  # `srt` is a scalar graphical parameter, so text() is called per label.
  lapply(seq_len(n), function(j) {
    text(pts$x[j], pts$y[j], labels[j], srt = srt[j], cex = cex[j],
         col = col[j], font = font[j])
  })
  invisible(NULL)
}

#' Draw labels along the ribbon, one character at a time
#'
#' Each character is placed on the ribbon and rotated to its local
#' direction, so a label bends with the ribbon. Labels read left to right on
#' screen: where the ribbon runs right to left, they are laid against the
#' direction of travel and turned the right way up. Character positions come
#' from the measured length of the offset curve, so they are right on curves
#' and straight runs alike.
#'
#' @param layout A ribbon `snake_layout`.
#' @param s Numeric vector, anchor positions.
#' @param offset Numeric scalar, offset of the text centre line.
#' @param labels Character vector.
#' @param cex,col,font Text settings.
#' @param anchor `"start"`: the label begins at `s` and runs on in the
#'   direction of travel; `"centre"`: the label is centred on `s`.
#' @noRd
draw_ribbon_curved_labels <- function(layout, s, offset, labels, cex, col,
                                      font = 1,
                                      anchor = c("start", "centre")) {
  anchor <- match.arg(anchor)
  n_bands <- nrow(layout$bands)
  lapply(seq_along(labels), function(j) {
    chars <- strsplit(labels[j], "", fixed = TRUE)[[1L]]
    if (length(chars) == 0L) return(invisible(NULL))
    w <- strwidth(chars, cex = cex, font = font)
    centre <- cumsum(w) - w / 2
    total <- sum(w)

    # Arc length along the offset curve around the anchor
    span <- 3 * total / max(ribbon_speed(layout, s[j], offset), 1e-9)
    grid <- seq(max(s[j] - span, 0), min(s[j] + span, n_bands),
                length.out = 600L)
    pts <- ribbon_xy(layout, grid, offset)
    arc <- c(0, cumsum(sqrt(diff(pts$x)^2 + diff(pts$y)^2)))
    keep <- c(TRUE, diff(arc) > 0)
    grid <- grid[keep]
    arc <- arc[keep]
    arc_at <- function(v) stats::approx(grid, arc, v, rule = 2)$y
    s_at <- function(v) stats::approx(arc, grid, v, rule = 2)$y

    anchor_arc <- arc_at(s[j])
    middle_arc <- if (anchor == "centre") anchor_arc else anchor_arc +
      total / 2
    middle <- ribbon_xy(layout, s_at(middle_arc), offset)
    flip <- ribbon_srt(middle$tx, middle$ty, upright = FALSE)
    flip <- flip > 90 && flip < 270
    # +1 when reading left to right on screen means moving along the ribbon
    reading <- if (flip) -1 else 1
    target <- if (anchor == "centre") {
      anchor_arc + reading * (centre - total / 2)
    } else if (reading > 0) {
      anchor_arc + centre
    } else {
      anchor_arc + total - centre
    }
    glyph <- ribbon_xy(layout, s_at(target), offset)
    srt <- ribbon_srt(glyph$tx, glyph$ty, upright = FALSE) +
      (if (flip) 180 else 0)
    # `srt` is a scalar graphical parameter, so text() is called per glyph.
    lapply(seq_along(chars), function(g) {
      text(glyph$x[g], glyph$y[g], chars[g], srt = srt[g], cex = cex,
           col = col, font = font)
    })
  })
  invisible(NULL)
}

#' Draw one label per band
#'
#' `where = "band"` writes each label inside the ribbon, following it from
#' the start of the band (on the meanders, from the start of its stroke).
#' `where = "gap"` writes it outside the ribbon: on the spiral, in the gap on
#' the inner side of the turn, which plays the part of the gap above a band
#' in the horizontal layout; on the meanders, beyond the apex of the turn where
#' the band starts.
#'
#' @param layout A ribbon `snake_layout`.
#' @param labels Character vector, one per band.
#' @param col,cex Text colour and size; `cex` is reduced to fit the room.
#' @param where `"band"` or `"gap"`.
#' @noRd
draw_ribbon_band_labels <- function(layout, labels, col = "#333333",
                                    cex = 0.85, where = c("band", "gap")) {
  where <- match.arg(where)
  p <- layout$params
  n <- nrow(layout$bands)
  stopifnot("one label per band is required" = length(labels) == n)
  band_start <- seq_len(n) - 1

  meander <- layout$orientation %in% meander_shapes
  if (meander && where == "gap") {
    return(draw_meander_apex_labels(layout, band_start, labels, col = col,
                                    cex = cex))
  }
  if (where == "band") {
    # strheight() measures capitals; with descenders a 0.45 fit leaves a
    # margin of band on either side, so stacked labels do not form a wall.
    offset <- 0
    fit <- ribbon_fit_cex(cex, 0.45 * p$band_height)
  } else {
    offset <- -(p$band_height + p$band_gap) / 2
    fit <- ribbon_fit_cex(cex, 0.9 * p$band_gap)
  }
  # Start a few plot units in, clear of the seam (spiral) or of the turn
  # (meanders).
  lead_in <- if (meander) {
    p$lead_in
  } else {
    6 / ribbon_speed(layout, band_start, offset)
  }
  draw_ribbon_curved_labels(layout, band_start + lead_in, offset, labels,
                            cex = fit, col = col)
}

#' Draw labels round the outside of a spiral, like a clock face
#'
#' @param layout A spiral `snake_layout`.
#' @param u Numeric vector, fraction of a turn (0 = 12 o'clock).
#' @param labels Character vector.
#' @param col,cex Text colour and size.
#' @noRd
draw_spiral_rim_labels <- function(layout, u, labels, col = "#888888",
                                   cex = 0.7) {
  if (length(u) == 0L) return(invisible(NULL))
  p <- layout$params
  phi <- p$sign * 2 * pi * u
  # No tick beside the label: the hour lines already cross the ribbon, and a
  # tick that short reads as stray punctuation.
  r_text <- p$r_rim + 8
  x <- p$cx + r_text * sin(phi)
  y <- p$cy - r_text * cos(phi)
  # Anchor each label on the side facing the centre, so it reads outwards.
  adj_x <- (1 - sin(phi)) / 2
  adj_y <- (1 - cos(phi)) / 2
  lapply(seq_along(labels), function(j) {
    text(x[j], y[j], labels[j], adj = c(adj_x[j], adj_y[j]),
         col = col, cex = cex)
  })
  invisible(NULL)
}

#' Draw labels beyond the apex of a meander's turns
#'
#' @param layout A wave, zigzag or serpent `snake_layout`.
#' @param s Numeric vector of band boundaries (apex positions).
#' @param labels Character vector.
#' @param col,cex Text colour and size.
#' @noRd
draw_meander_apex_labels <- function(layout, s, labels, col = "#666666",
                                  cex = 0.6) {
  if (length(s) == 0L) return(invisible(NULL))
  p <- layout$params
  pts <- ribbon_xy(layout, s)
  top <- pts$y < (p$y_top + p$y_bottom) / 2
  clear <- p$band_height / 2 + 3
  y <- ifelse(top, pts$y - clear, pts$y + clear)
  adj_y <- ifelse(top, 0, 1)
  lapply(seq_along(labels), function(j) {
    text(pts$x[j], y[j], labels[j], adj = c(0.5, adj_y[j]), col = col,
         cex = cex)
  })
  invisible(NULL)
}

#' Draw an axis beside a meander's first band
#'
#' Labels sit level with their position on the first band, on its outer
#' side, as the time axis of the vertical layout does.
#'
#' @param layout A wave, zigzag or serpent `snake_layout`.
#' @param u Numeric vector, fraction of the first band.
#' @param labels Character vector.
#' @param col,cex Text colour and size.
#' @noRd
draw_meander_axis <- function(layout, u, labels, col = "#888888",
                              cex = 0.7) {
  if (length(u) == 0L) return(invisible(NULL))
  p <- layout$params
  pts <- ribbon_xy(layout, u)
  # Near the turns the band runs almost across the page, so successive
  # labels come close in height; keep a label only when it clears the last
  # one kept. abs(): the canvas's y axis points down, where strheight() is
  # negative.
  room <- 1.2 * abs(strheight("Mg", cex = cex))
  keep <- Reduce(function(kept, j) {
    if (length(kept) == 0L ||
        abs(pts$y[j] - pts$y[kept[length(kept)]]) >= room) {
      c(kept, j)
    } else {
      kept
    }
  }, seq_along(u), integer(0))
  text(rep(p$axis_x, length(keep)), pts$y[keep], labels[keep],
       adj = c(p$axis_adj, 0.5), col = col, cex = cex)
  invisible(NULL)
}
