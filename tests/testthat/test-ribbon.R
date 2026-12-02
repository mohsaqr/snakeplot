# Ribbon layouts (spiral and wave): geometry, mapping formulae and the three
# plot functions that offer them.

with_null_device <- function(code) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  force(code)
}

angle_of <- function(layout, pt) {
  # Screen angle clockwise from 12 o'clock, in [0, 2 * pi)
  p <- layout$params
  atan2(pt$x - p$cx, p$cy - pt$y) %% (2 * pi)
}

describe("compute_spiral_layout()", {
  it("returns one continuous turn per band and no U-turns", {
    lay <- compute_snake_layout(5, band_height = 20, band_gap = 10,
                                plot_width = 400, orientation = "spiral")
    expect_s3_class(lay, "snake_layout")
    expect_identical(lay$orientation, "spiral")
    expect_length(lay$arcs, 0L)
    bands <- as.data.frame(lay)
    expect_identical(nrow(bands), 5L)
    expect_identical(bands$i, 0:4)
    # Continuity: each turn ends where the next starts, one pitch further out
    expect_equal(bands$r_start[-1L], bands$r_end[-5L])
    expect_equal(bands$r_end - bands$r_start, rep(30, 5))
    expect_equal(bands$theta_end - bands$theta_start, rep(2 * pi, 5))
    expect_true(all(bands$direction == "cw"))
    expect_identical(bands$direction, bands$read_direction)
  })

  it("makes the first turn as long as a band (plot_width)", {
    lay <- compute_spiral_layout(3, band_height = 20, band_gap = 10,
                                 plot_width = 400)
    expect_equal(2 * pi * lay$params$r0, 400)
    # A tiny plot_width never lets the first turn cross the centre
    small <- compute_spiral_layout(3, band_height = 20, band_gap = 10,
                                   plot_width = 10)
    expect_equal(small$params$r0, 30)
  })

  it("winds anticlockwise when starting from the right", {
    lay <- compute_spiral_layout(2, start_from = "right")
    expect_true(all(lay$bands$direction == "ccw"))
    expect_identical(lay$params$sign, -1)
  })

  it("keeps the whole spiral and its rim inside the canvas", {
    lay <- compute_spiral_layout(12, band_height = 28, band_gap = 6)
    p <- lay$params
    edge <- spiral_xy(lay, seq(0, 12, by = 0.01), p$band_height / 2)
    expect_true(all(edge$x > 0 & edge$x < lay$canvas$width))
    expect_true(all(edge$y > 0 & edge$y < lay$canvas$height))
    expect_gt(p$r_rim, max(sqrt((edge$x - p$cx)^2 + (edge$y - p$cy)^2)))
    # The rim labels have room on every side
    expect_gt(p$cx - p$r_rim, unname(p$margin["left"]))
    expect_gt(p$cy - p$r_rim, unname(p$margin["top"]))
  })

  it("rejects an empty spiral", {
    expect_error(compute_spiral_layout(0))
  })
})

describe("spiral_xy()", {
  lay <- compute_spiral_layout(4, band_height = 20, band_gap = 10,
                               plot_width = 400)
  p <- lay$params

  it("matches hand-computed points of the Archimedean spiral", {
    # Start: 12 o'clock at radius r0 (canvas y points down)
    start <- spiral_xy(lay, 0)
    expect_equal(c(start$x, start$y), c(p$cx, p$cy - p$r0))
    # A quarter turn clockwise: 3 o'clock, a quarter pitch further out
    quarter <- spiral_xy(lay, 0.25)
    expect_equal(c(quarter$x, quarter$y), c(p$cx + p$r0 + 7.5, p$cy))
    # Two and a half turns with an outward offset of 4: 6 o'clock
    deep <- spiral_xy(lay, 2.5, offset = 4)
    expect_equal(c(deep$x, deep$y), c(p$cx, p$cy + p$r0 + 75 + 4))
    # Anticlockwise: a quarter turn reaches 9 o'clock
    ccw <- compute_spiral_layout(4, band_height = 20, band_gap = 10,
                                 plot_width = 400, start_from = "right")
    q_ccw <- spiral_xy(ccw, 0.25)
    expect_equal(c(q_ccw$x, q_ccw$y),
                 c(ccw$params$cx - ccw$params$r0 - 7.5, ccw$params$cy))
  })

  it("puts the same fraction of every turn on the same spoke", {
    u <- c(0.1, 0.37, 0.8)
    angles <- vapply(0:3, function(k) angle_of(lay, spiral_xy(lay, k + u)),
                     numeric(3))
    expect_equal(angles - angles[, 1L], matrix(0, 3, 4))
    expect_equal(angles[, 1L], 2 * pi * u)
  })

  it("returns a unit tangent along the direction of travel", {
    s <- seq(0.01, 3.99, length.out = 37)
    pts <- spiral_xy(lay, s)
    expect_equal(pts$tx^2 + pts$ty^2, rep(1, 37))
    ahead <- spiral_xy(lay, s + 1e-6)
    step <- cbind(ahead$x - pts$x, ahead$y - pts$y)
    step <- step / sqrt(rowSums(step^2))
    expect_equal(step, cbind(pts$tx, pts$ty), tolerance = 1e-4,
                 ignore_attr = TRUE)
  })

  it("grows the radius linearly with distance travelled", {
    s <- seq(0, 4, length.out = 41)
    pts <- spiral_xy(lay, s)
    radius <- sqrt((pts$x - p$cx)^2 + (pts$y - p$cy)^2)
    expect_equal(radius, p$r0 + p$pitch * s)
  })
})

describe("ribbon text helpers", {
  it("never turns straight labels upside down", {
    a <- seq(-4 * pi, 4 * pi, length.out = 401)
    srt <- ribbon_srt(cos(a), sin(a))
    expect_true(all(cos(srt * pi / 180) >= -sqrt(.Machine$double.eps)))
    # Without `upright`, the angle is the direction of travel (y down)
    expect_equal(ribbon_srt(c(1, 0, -1, 0), c(0, 1, 0, -1), upright = FALSE),
                 c(0, 270, 180, 90))
  })

  it("shrinks text only when it does not fit", {
    with_null_device({
      plot.new()
      plot.window(c(0, 100), c(0, 100))
      roomy <- ribbon_fit_cex(0.8, room = 1e6)
      tight <- ribbon_fit_cex(0.8, room = strheight("Mg", cex = 0.4))
      expect_identical(roomy, 0.8)
      expect_equal(tight, 0.4)
    })
  })

  it("shrinks text on a canvas whose y axis points down", {
    # The ribbon canvases run y downwards, where strheight() is negative
    with_null_device({
      plot.new()
      plot.window(c(0, 100), c(100, 0))
      expect_lt(strheight("Mg"), 0)
      tight <- ribbon_fit_cex(0.8, room = abs(strheight("Mg", cex = 0.4)))
      expect_equal(tight, 0.4)
    })
  })
})

describe("draw_meander_axis()", {
  it("drops labels that would overlap the one above", {
    lay <- compute_serpent_layout(10, plot_width = 300)
    drawn <- with_null_device({
      setup_canvas(lay)
      expect_lt(strheight("Mg", cex = 0.7), 0)
      captured <- NULL
      trace_text <- function(x, y, labels, ...) captured <<- y
      local_mocked_bindings(text = trace_text, .package = "snakeplot")
      draw_meander_axis(lay, (seq_len(12) - 0.5) / 12, month.abb)
      list(y = captured, room = 1.2 * abs(strheight("Mg", cex = 0.7)))
    })
    expect_lt(length(drawn$y), 12)
    expect_gt(length(drawn$y), 6)
    expect_true(all(abs(diff(drawn$y)) >= drawn$room))
  })
})

describe("ribbon_event_sectors()", {
  lay <- compute_spiral_layout(3, band_height = 20, band_gap = 10,
                               plot_width = 400)
  events <- data.frame(
    day = factor(c("Mon", "Tue", "Tue", "Wed"),
                 levels = c("Mon", "Tue", "Wed")),
    start = c(360, 720, 1400, 900),
    duration = c(540, 0, 120, 60)
  )
  sectors <- ribbon_event_sectors(lay, events, day_start = 360,
                                  day_end = 1440, tick_width = 3)

  it("maps clock time to the fraction of the day's turn", {
    expect_identical(sectors$day, c(1L, 2L, 2L, 3L))
    # 6 AM on day 1 starts the spiral; noon on day 2 is a third of turn 2
    expect_equal(sectors$s0, c(0, 1 + 1 / 3, 1 + 1040 / 1080, 2.5))
    # 9 hours of an 18-hour window is half a turn
    expect_equal(sectors$s1[1L], 0.5)
    expect_equal(sectors$s1[4L], 2.5 + 60 / 1080)
  })

  it("gives instantaneous events tick_width of ribbon", {
    # Speed of the Archimedean spiral: sqrt((2 pi r)^2 + pitch^2) per turn
    p <- lay$params
    r <- p$r0 + p$pitch * sectors$s0[2L]
    speed <- sqrt((2 * pi * r)^2 + p$pitch^2)
    expect_equal((sectors$s1[2L] - sectors$s0[2L]) * speed, 3,
                 tolerance = 1e-6)
  })

  it("clips events at the end of the day's window", {
    expect_equal(sectors$s1[3L], 2)
    expect_true(all(sectors$s1 <= sectors$day))
    expect_true(all(sectors$s1 > sectors$s0))
  })
})

describe("compute_wave_layout()", {
  lay <- compute_snake_layout(4, band_height = 20, band_gap = 10,
                              plot_width = 200, orientation = "wave")
  p <- lay$params
  r <- 15
  quarter <- pi * r / 2

  it("returns one stroke per band, alternating down and up", {
    expect_identical(lay$orientation, "wave")
    expect_length(lay$arcs, 0L)
    bands <- as.data.frame(lay)
    expect_identical(bands$direction, c("ttb", "btt", "ttb", "btt"))
    expect_equal(diff(bands$x_center), rep(30, 3))
    expect_equal(p$turn_r, r)
    expect_equal(p$stroke, 200 - 2 * quarter)
    expect_equal(bands$y_bottom - bands$y_top, rep(p$stroke, 4))
  })

  it("matches hand-computed points of the meander", {
    # Start: apex of the opening hook, travelling right
    start <- wave_xy(lay, 0)
    expect_equal(c(start$x, start$y, start$tx, start$ty),
                 c(p$x0 - r, p$y_top - r, 1, 0))
    # Middle of the first stroke, travelling down
    mid <- wave_xy(lay, 0.5)
    expect_equal(c(mid$x, mid$y, mid$tx, mid$ty),
                 c(p$x0, (p$y_top + p$y_bottom) / 2, 0, 1))
    # First band boundary: apex of the bottom turn
    apex <- wave_xy(lay, 1)
    expect_equal(c(apex$x, apex$y, apex$tx, apex$ty),
                 c(p$x0 + r, p$y_bottom + r, 1, 0))
    # Middle of the second stroke, travelling up; offset to the left of
    # travel is towards +x
    up <- wave_xy(lay, 1.5, offset = 4)
    expect_equal(c(up$x, up$y, up$ty),
                 c(p$x0 + 30 + 4, (p$y_top + p$y_bottom) / 2, -1))
  })

  it("is continuous and plot_width long per band", {
    s <- seq(0, 4, length.out = 40001)
    pts <- wave_xy(lay, s)
    step <- sqrt(diff(pts$x)^2 + diff(pts$y)^2)
    expect_lt(max(step), 2 * 200 / 10000)
    band <- rep(1:4, each = 10000)
    expect_equal(as.vector(tapply(step, band, sum)), rep(200, 4),
                 tolerance = 1e-6)
    expect_equal(pts$tx^2 + pts$ty^2, rep(1, 40001))
  })

  it("draws a pure wave at the shortest plot_width", {
    pure <- compute_wave_layout(3, band_height = 20, band_gap = 10,
                                plot_width = pi * 15)
    expect_equal(pure$params$stroke, 0)
  })

  it("refuses bands shorter than half a turn", {
    expect_error(compute_wave_layout(3, band_height = 20, band_gap = 10,
                                     plot_width = 40),
                 class = "snakeplot_bad_input")
  })

  it("mirrors the meander when starting from the right", {
    left <- compute_wave_layout(4, band_height = 20, band_gap = 10,
                                plot_width = 200)
    right <- compute_wave_layout(4, band_height = 20, band_gap = 10,
                                 plot_width = 200, start_from = "right")
    expect_equal(right$bands$x_center, rev(left$bands$x_center))
    expect_equal(wave_xy(right, 0)$tx, -1)
  })

  it("keeps the ribbon inside the canvas", {
    edge <- lapply(c(-10, 10), function(o) {
      wave_xy(lay, seq(0, 4, by = 0.001), o)
    })
    xs <- unlist(lapply(edge, `[[`, "x"))
    ys <- unlist(lapply(edge, `[[`, "y"))
    expect_true(all(xs > 0 & xs < lay$canvas$width))
    expect_true(all(ys > 0 & ys < lay$canvas$height))
  })
})

band_lengths <- function(layout, steps = 20000L) {
  n <- nrow(layout$bands)
  s <- seq(0, n, length.out = n * steps + 1L)
  pts <- ribbon_xy(layout, s)
  step <- sqrt(diff(pts$x)^2 + diff(pts$y)^2)
  list(lengths = as.vector(tapply(step, rep(seq_len(n), each = steps), sum)),
       max_step = max(step), unit = pts$tx^2 + pts$ty^2)
}

min_clearance <- function(layout, steps = 300L) {
  # Smallest distance between centre-line points more than half a band
  # apart along the ribbon
  n <- nrow(layout$bands)
  s <- seq(0, n, length.out = n * steps + 1L)
  pts <- ribbon_xy(layout, s)
  apart <- abs(outer(s, s, `-`)) > 0.5
  dist <- sqrt(outer(pts$x, pts$x, `-`)^2 + outer(pts$y, pts$y, `-`)^2)
  min(dist[apart])
}

describe("compute_zigzag_layout()", {
  lay <- compute_snake_layout(4, band_height = 20, band_gap = 10,
                              plot_width = 200, orientation = "zigzag")
  p <- lay$params
  r <- 15

  it("solves the stroke height so each band is plot_width long", {
    measured <- band_lengths(lay)
    expect_equal(measured$lengths, rep(200, 4), tolerance = 1e-6)
    expect_lt(measured$max_step, 2 * 200 / 20000)
    expect_equal(measured$unit, rep(1, length(measured$unit)))
    # The closed form used to solve it
    beta <- atan2(60, p$height)
    expect_equal(sqrt(60^2 + p$height^2) - 2 * r / tan(beta) +
                   r * (pi - 2 * beta), 200)
  })

  it("matches hand-computed points", {
    expect_identical(p$advance, 60)
    expect_identical(p$turn_r, r)
    # Starts at the top of its first corner, travelling right
    start <- zigzag_xy(lay, 0)
    expect_equal(c(start$x, start$y, start$tx, start$ty),
                 c(p$x0, p$y_top, 1, 0))
    # Middle of the first stroke: halfway between the corners, slanting
    # down-right at angle beta from the vertical
    mid <- zigzag_xy(lay, 0.5)
    expect_equal(c(mid$x, mid$y), c(p$x0 + 30, (p$y_top + p$y_bottom) / 2))
    expect_equal(c(mid$tx, mid$ty), c(sin(p$beta), cos(p$beta)))
    # First band boundary: bottom of the next corner, one advance on
    apex <- zigzag_xy(lay, 1)
    expect_equal(c(apex$x, apex$y, apex$tx, apex$ty),
                 c(p$x0 + 60, p$y_bottom, 1, 0))
    # Second band climbs
    expect_lt(zigzag_xy(lay, 1.5)$ty, 0)
  })

  it("keeps neighbouring strokes clear of each other", {
    expect_gte(min_clearance(lay), p$pitch * (1 - 1e-6))
  })

  it("refuses bands no longer than their advance", {
    expect_error(compute_zigzag_layout(3, band_height = 20, band_gap = 10,
                                       plot_width = 60),
                 class = "snakeplot_bad_input")
  })

  it("mirrors when starting from the right", {
    left <- compute_zigzag_layout(4, plot_width = 250)
    right <- compute_zigzag_layout(4, plot_width = 250, start_from = "right")
    expect_equal(right$bands$x_center, rev(left$bands$x_center))
    expect_equal(zigzag_xy(right, 0)$tx, -1)
  })
})

describe("compute_serpent_layout()", {
  lay <- compute_snake_layout(4, band_height = 20, band_gap = 10,
                              plot_width = 300, orientation = "serpent")
  p <- lay$params

  it("follows the serpenoid heading exactly", {
    a <- c(0.1, 0.25, 0.5, 0.9)
    pts <- serpent_xy(lay, a)
    heading <- serpent_alpha * sin(pi * a)
    expect_equal(atan2(pts$ty, pts$tx), heading)
    # Odd bands swing the other way
    up <- serpent_xy(lay, 1 + a)
    expect_equal(atan2(up$ty, up$tx), -heading)
  })

  it("advances L * J0(alpha) per band, as theory predicts", {
    # x advance of one band: integral of cos(alpha sin(pi a)) = J0(alpha)
    expect_equal(p$advance, 300 * besselJ(serpent_alpha, 0),
                 tolerance = 1e-6)
    depth <- stats::integrate(function(a) sin(serpent_alpha * sin(pi * a)),
                              0, 1)$value
    expect_equal(p$depth, 300 * depth, tolerance = 1e-6)
    ends <- serpent_xy(lay, 0:4)
    expect_equal(diff(ends$x), rep(p$advance, 4), tolerance = 1e-6)
  })

  it("makes each band plot_width long and continuous", {
    measured <- band_lengths(lay)
    expect_equal(measured$lengths, rep(300, 4), tolerance = 1e-5)
    expect_lt(measured$max_step, 2 * 300 / 20000)
  })

  it("keeps neighbouring bends clear of each other", {
    expect_gte(min_clearance(lay), p$pitch * 0.999)
    shortest <- compute_serpent_layout(4, band_height = 20, band_gap = 10,
                                       plot_width = serpent_min_length(20, 10))
    expect_gte(min_clearance(shortest), shortest$params$pitch * 0.99)
  })

  it("refuses bands so short that the ribbon would overlap", {
    expect_error(compute_serpent_layout(3, plot_width = 100),
                 class = "snakeplot_bad_input")
  })

  it("fits the folded bends inside the canvas", {
    edge <- lapply(c(-10, 10), function(o) {
      serpent_xy(lay, seq(0, 4, by = 0.001), o)
    })
    xs <- unlist(lapply(edge, `[[`, "x"))
    ys <- unlist(lapply(edge, `[[`, "y"))
    expect_true(all(xs > 0 & xs < lay$canvas$width))
    expect_true(all(ys > 0 & ys < lay$canvas$height))
  })
})

describe("the plot functions with zigzag and serpent", {
  set.seed(1)
  sessions <- data.frame(
    day = rep(c("Mon", "Tue", "Wed", "Thu", "Fri"), each = 4),
    start = round(runif(20, 420, 1260)),
    duration = round(runif(20, 20, 120))
  )
  set.seed(42)
  actions <- sample(c("Read", "Write", "Discuss", "Plan", "Review"), 75,
                    replace = TRUE)
  phases <- data.frame(
    role  = c("PhD student", "Postdoc", "Lecturer"),
    start = c("2016-01", "2019-07", "2021-09"),
    end   = c("2019-06", "2021-08", "2025-12")
  )

  it("use their own default band length", {
    with_null_device({
      zig <- activity_snake(sessions, orientation = "zigzag")
      serp <- activity_snake(sessions, orientation = "serpent")
    })
    expect_identical(zig$params$plot_width, 150)
    expect_identical(serp$params$plot_width, 200)
    expect_identical(nrow(as.data.frame(serp)), 5L)
  })

  it("draw every plot type, both ways round", {
    with_null_device({
      lapply(c("zigzag", "serpent"), function(shape) {
        expect_no_error(activity_snake(sessions, orientation = shape,
                                       start_from = "right",
                                       show_count = TRUE, title = shape))
        expect_null(sequence_snake(actions, orientation = shape,
                                   show_state = TRUE, show_numbers = TRUE))
        expect_no_error(sequence_snake(actions, orientation = shape,
                                       style = "rug", show_ticks = TRUE))
        expect_no_error(timeline_snake(phases, rows = 10,
                                       tick_labels = month.abb,
                                       orientation = shape))
      })
    })
  })

  it("pass the size errors on", {
    with_null_device({
      expect_error(sequence_snake(actions, orientation = "zigzag",
                                  plot_width = 50),
                   class = "snakeplot_bad_input")
      expect_error(activity_snake(sessions, orientation = "serpent",
                                  plot_width = 80),
                   class = "snakeplot_bad_input")
    })
  })
})

describe("activity_snake(orientation = \"wave\")", {
  set.seed(1)
  sessions <- data.frame(
    day = rep(c("Mon", "Tue", "Wed", "Thu", "Fri"), each = 4),
    start = round(runif(20, 420, 1260)),
    duration = round(runif(20, 20, 120))
  )

  it("returns a wave layout with one stroke per day", {
    lay <- with_null_device(activity_snake(sessions, orientation = "wave"))
    expect_identical(lay$orientation, "wave")
    expect_identical(nrow(as.data.frame(lay)), 5L)
    expect_identical(lay$params$plot_width, 130)
    expect_equal(unname(lay$params$margin), c(30, 20, 50, 60))
  })

  it("draws with every option, both ways round", {
    with_null_device({
      expect_no_error(activity_snake(sessions, orientation = "wave",
                                     start_from = "right",
                                     show_count = TRUE, title = "Week"))
      expect_no_error(activity_snake(sessions, orientation = "wave",
                                     plot_width = 75, show_grid = FALSE,
                                     show_hour_labels = FALSE,
                                     show_arc_labels = FALSE,
                                     shadow = FALSE))
    })
  })

  it("maps clock time along each band", {
    lay <- compute_wave_layout(5, plot_width = 250)
    data <- data.frame(day = factor("b", levels = c("a", "b")), start = 900,
                       duration = 540)
    sectors <- ribbon_event_sectors(lay, data, day_start = 360,
                                    day_end = 1440, tick_width = 1.5)
    expect_equal(c(sectors$s0, sectors$s1), c(1.5, 2))
  })
})

describe("sequence_snake() and timeline_snake() as a wave", {
  set.seed(42)
  actions <- sample(c("Read", "Write", "Discuss", "Plan", "Review"), 75,
                    replace = TRUE)
  phases <- data.frame(
    role  = c("PhD student", "Postdoc", "Lecturer"),
    start = c("2016-01", "2019-07", "2021-09"),
    end   = c("2019-06", "2021-08", "2025-12")
  )

  it("draws blocks, rugs and calendars", {
    with_null_device({
      expect_null(sequence_snake(actions, orientation = "wave",
                                 show_state = TRUE, show_numbers = TRUE))
      expect_no_error(sequence_snake(actions, orientation = "wave",
                                     rows = 9, plot_width = pi * 23,
                                     show_ticks = TRUE,
                                     block_labels = seq_along(actions)))
      expect_no_error(sequence_snake(actions, orientation = "wave",
                                     style = "rug", jitter = 0.4,
                                     start_from = "right"))
      expect_no_error(timeline_snake(phases, rows = 10,
                                     tick_labels = month.abb,
                                     orientation = "wave"))
    })
  })

  it("refuses a wave too short for its turns", {
    with_null_device(
      expect_error(sequence_snake(actions, orientation = "wave",
                                  plot_width = 20),
                   class = "snakeplot_bad_input")
    )
  })
})

describe("activity_snake(orientation = \"spiral\")", {
  set.seed(1)
  sessions <- data.frame(
    day = rep(c("Mon", "Tue", "Wed", "Thu", "Fri"), each = 4),
    start = round(runif(20, 420, 1260)),
    duration = round(runif(20, 20, 120))
  )

  it("returns a spiral layout with one turn per day", {
    lay <- with_null_device(activity_snake(sessions, orientation = "spiral"))
    expect_identical(lay$orientation, "spiral")
    expect_identical(nrow(as.data.frame(lay)), 5L)
    expect_length(lay$arcs, 0L)
    # Spiral defaults: a narrow gap and margins centred on the spiral
    expect_identical(lay$params$band_gap, 6)
    expect_equal(unname(lay$params$margin), c(30, 20, 50, 20))
  })

  it("keeps sizes the caller set", {
    lay <- with_null_device(
      activity_snake(sessions, orientation = "spiral", band_gap = 12,
                     margin = c(top = 5, right = 5, bottom = 5, left = 5))
    )
    expect_identical(lay$params$band_gap, 12)
    expect_equal(unname(lay$params$margin), c(5, 5, 5, 5))
  })

  it("adds room for a title without losing the spiral margins", {
    lay <- with_null_device(
      activity_snake(sessions, orientation = "spiral", title = "Week")
    )
    expect_equal(unname(lay$params$margin), c(48, 20, 50, 20))
  })

  it("draws with every option, both ways round", {
    with_null_device({
      expect_no_error(activity_snake(
        sessions, orientation = "spiral", start_from = "right",
        show_count = TRUE, legend = list(list(label = "Session",
                                              color = "#E69F00"))
      ))
      expect_no_error(activity_snake(
        sessions, orientation = "spiral", show_grid = FALSE,
        show_hour_labels = FALSE, show_arc_labels = FALSE, shadow = FALSE,
        show_total = FALSE, band_color = c("#3d3d4a", "#55556a")
      ))
      expect_no_error(activity_snake(
        sessions[sessions$day == "Mon", ], orientation = "spiral",
        day_start = 0, day_end = 1440
      ))
    })
  })

  it("draws timestamps from the bundled data", {
    beeps <- subset(ema_beeps, id == "xcVDLRQOwn", select = start_time)
    lay <- with_null_device(activity_snake(beeps, orientation = "spiral"))
    expect_identical(nrow(as.data.frame(lay)), 14L)
  })

  it("keeps circles round on the device", {
    with_null_device({
      # The plot restores `mar` on exit; with zero margins already set, the
      # plot region read afterwards is the one the spiral was drawn in. The
      # canvas is taller than wide, so with asp = NA the scales would differ.
      par(mar = c(0, 0, 0, 0))
      activity_snake(sessions, orientation = "spiral")
      usr <- par("usr")
      pin <- par("pin")
      expect_equal((usr[2L] - usr[1L]) / pin[1L],
                   abs(usr[4L] - usr[3L]) / pin[2L], tolerance = 1e-6)
    })
  })

  it("restores the caller's graphical parameters", {
    with_null_device({
      before <- par("mar", "xpd")
      activity_snake(sessions, orientation = "spiral")
      expect_identical(par("mar", "xpd"), before)
    })
  })
})

describe("sequence_snake(orientation = \"spiral\")", {
  set.seed(42)
  actions <- sample(c("Read", "Write", "Discuss", "Plan", "Review"), 75,
                    replace = TRUE)

  it("draws blocks with every labelling option", {
    with_null_device({
      expect_null(sequence_snake(actions, orientation = "spiral"))
      expect_no_error(sequence_snake(actions, orientation = "spiral",
                                     show_state = TRUE, show_numbers = TRUE,
                                     border_color = "white", title = "T"))
      expect_no_error(sequence_snake(actions, orientation = "spiral",
                                     show_ticks = TRUE,
                                     block_labels = seq_along(actions)))
      expect_no_error(sequence_snake(actions, orientation = "spiral",
                                     rows = 5, tick_labels = LETTERS[1:5],
                                     band_labels = paste("Round", 1:5),
                                     transition_labels = c("a", "b", "c")))
      expect_no_error(sequence_snake(actions, orientation = "spiral",
                                     transition_labels = c("x", "y"),
                                     transition_pos = c(10.5, 40),
                                     start_from = "right",
                                     show_labels = FALSE,
                                     show_legend = FALSE))
    })
  })

  it("draws rugs with and without jitter", {
    on_task <- sample(c("On", "Off"), 300, replace = TRUE, prob = c(4, 1))
    with_null_device({
      expect_no_error(sequence_snake(on_task, style = "rug", rows = 6,
                                     orientation = "spiral"))
      expect_no_error(sequence_snake(on_task, style = "rug", rows = 6,
                                     jitter = 0.5, orientation = "spiral"))
    })
  })

  it("handles more turns than blocks", {
    with_null_device(
      expect_no_error(sequence_snake(c("A", "B"), rows = 4,
                                     orientation = "spiral"))
    )
  })

  it("rejects unknown shapes", {
    with_null_device(
      expect_error(sequence_snake(actions, orientation = "circle"))
    )
  })
})

describe("timeline_snake(orientation = \"spiral\")", {
  phases <- data.frame(
    role  = c("PhD student", "Postdoc", "Lecturer"),
    start = c("2016-01", "2019-07", "2021-09"),
    end   = c("2019-06", "2021-08", "2025-12")
  )

  it("draws a calendar spiral, one turn per year", {
    with_null_device({
      expect_null(timeline_snake(phases, rows = 10, tick_labels = month.abb,
                                 orientation = "spiral"))
      expect_no_error(timeline_snake(phases, orientation = "spiral",
                                     start_from = "right"))
    })
  })
})

describe("functions without a spiral", {
  it("refuse orientation = \"spiral\"", {
    # match.arg() raises an unclassed base R error, so only its occurrence
    # can be asserted.
    with_null_device(
      expect_error(line_snake(data.frame(day = "d", time = 600, value = 1),
                              orientation = "spiral"))
    )
  })
})
