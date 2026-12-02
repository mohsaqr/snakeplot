# Regression tests for the defects found in the 2026-12 review of the package.
# Each block names the wrong result it guards against.

draw <- function(expr) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  force(expr)
}

describe("parse_time() chooses one format for the whole vector", {
  it("reads month-first dates when day-first cannot read them all", {
    got <- parse_time(c("01/13/2024 10:00:00", "02/01/2024 10:00:00"))
    expect_equal(format(got, "%Y-%m-%d"), c("2024-01-13", "2024-02-01"))
  })

  it("still prefers day-first when both orders read every value", {
    got <- parse_time(c("01/02/2024 10:00:00", "03/04/2024 10:00:00"))
    expect_equal(format(got, "%Y-%m-%d"), c("2024-02-01", "2024-04-03"))
  })

  it("parses a vector that is mostly NA", {
    got <- parse_time(c("2024-01-01 10:00:00", NA, NA))
    expect_s3_class(got, "POSIXct")
    expect_equal(format(got[1L], "%Y-%m-%d %H:%M"), "2024-01-01 10:00")
    expect_true(all(is.na(got[2:3])))
  })

  it("returns NULL for all-NA numbers instead of failing", {
    expect_null(parse_time(c(NA_real_, NA_real_)))
  })

  it("reads a trailing Z as UTC", {
    got <- parse_time("2024-01-01T23:30:00Z")
    expect_equal(as.numeric(got),
                 as.numeric(as.POSIXct("2024-01-01 23:30:00", tz = "UTC")))
    expect_equal(format(got, "%H:%M"), "23:30")
  })

  it("keeps a UTC offset", {
    got <- parse_time("2024-01-01 10:00:00+0200")
    expect_equal(as.numeric(got),
                 as.numeric(as.POSIXct("2024-01-01 08:00:00", tz = "UTC")))
  })
})

describe("format_duration() and minutes_to_label()", {
  it("carries rounded minutes into the hour", {
    expect_equal(format_duration(59.6), "1h 0m")
    expect_equal(format_duration(119.7), "2h 0m")
    expect_equal(format_duration(59.4), "59m")
    expect_equal(format_duration(155), "2h 35m")
  })

  it("labels a time off the hour with its minutes", {
    expect_equal(minutes_to_label(390), "6:30AM")
    expect_equal(minutes_to_label(c(0, 360, 720, 1260, 1440)),
                 c("12AM", "6AM", "12PM", "9PM", "12AM"))
    expect_equal(minutes_to_label(numeric(0)), character(0))
  })
})

describe("hour_marks()", {
  it("is empty when the window holds no whole hour", {
    expect_equal(hour_marks(370, 410), numeric(0))
    expect_equal(hour_marks(360, 480), c(360, 420, 480))
    expect_equal(hour_marks(360, 1320, by = 180), seq(360, 1320, by = 180))
  })

  it("lets activity_snake() and line_snake() draw such a window", {
    d <- data.frame(day = "Mon", start = 380, duration = 5)
    expect_no_error(draw(activity_snake(d, day_start = 370, day_end = 410)))
    expect_no_error(draw(activity_snake(d, day_start = 370, day_end = 410,
                                        orientation = "spiral")))
    expect_no_error(draw(line_snake(1:10, day_start = 10, day_end = 50)))
  })
})

describe("net_score()", {
  it("is 0 for a symmetric item with an even number of levels", {
    m <- matrix(c(10, 40, 40, 10,
                  30, 20, 20, 30), 2, byrow = TRUE)
    expect_equal(net_score(m), c(0, 0))
  })

  it("sets the lower half against the upper half (hand-computed)", {
    # 4 levels: (30 + 40 - 10 - 20) / 100; 6 levels: (3 * 10 - 3 * 20) / 90
    expect_equal(net_score(matrix(c(10, 20, 30, 40), 1)), 0.4)
    expect_equal(net_score(matrix(c(20, 20, 20, 10, 10, 10), 1)), -1 / 3)
  })

  it("leaves the middle level out with an odd number of levels", {
    expect_equal(net_score(matrix(c(10, 20, 40, 20, 10), 1)), 0)
    expect_equal(net_score(matrix(c(0, 10, 50, 30, 10), 1)), 0.3)
  })

  it("is antisymmetric under reversal of the levels", {
    set.seed(11)
    m <- matrix(sample(1:50, 30, replace = TRUE), 5)
    expect_equal(net_score(m[, rev(seq_len(ncol(m)))]), -net_score(m))
  })
})

describe("activity_snake() days", {
  it("keeps two dates on the same weekday in separate bands", {
    ts <- as.POSIXct(c("2024-01-01 10:00", "2024-01-08 11:00"))
    layout <- draw(activity_snake(ts))
    expect_equal(nrow(layout$bands), 2L)
  })

  it("still names up to seven distinct weekdays by weekday", {
    ts <- as.POSIXct("2024-01-01 10:00") + 86400 * 0:2
    out <- prepare_timestamps(data.frame(timestamp = ts))
    expect_equal(levels(out$day), format(ts, "%a"))
  })

  it("widens the window for text timestamps too", {
    layout <- draw(activity_snake(c("2024-01-01 03:00:00",
                                    "2024-01-02 04:30:00")))
    expect_s3_class(layout, "snake_layout")
    expect_no_message(draw(activity_snake(c("2024-01-01 03:00:00",
                                            "2024-01-02 04:30:00"))))
  })

  it("says when events fall outside the window, and draws the rest", {
    d <- data.frame(day = c("Mon", "Tue"), start = c(600, 120),
                    duration = c(30, 30))
    expect_message(draw(activity_snake(d)), "1 events outside")
    expect_message(draw(activity_snake(d, orientation = "spiral")),
                   "1 events outside")
  })

  it("keeps an explicit default on the spiral", {
    d <- data.frame(day = c("Mon", "Tue"), start = c(600, 700),
                    duration = c(30, 30))
    kept <- draw(activity_snake(d, orientation = "spiral", band_gap = 18))
    auto <- draw(activity_snake(d, orientation = "spiral"))
    expect_equal(kept$params$band_gap, 18)
    expect_equal(auto$params$band_gap, 6)
  })
})

describe("timeline_snake() months", {
  count_blocks <- function(phases) {
    seen <- NULL
    testthat::local_mocked_bindings(
      sequence_snake = function(sequence, ...) {
        seen <<- list(sequence = sequence, ...)
        invisible(NULL)
      }
    )
    timeline_snake(phases)
    seen
  }

  it("counts every month a phase touches", {
    got <- count_blocks(data.frame(
      role = c("A", "B"),
      start = c("2020-01-15", "2020-03-11"),
      end = c("2020-03-10", "2020-12-31")
    ))
    expect_equal(as.vector(table(got$sequence)[c("A", "B")]), c(3L, 10L))
  })

  it("does not skip February for a start on the 31st", {
    got <- count_blocks(data.frame(role = c("A", "B"),
                                   start = c("2020-01-31", "2020-05-01"),
                                   end = c("2020-04-30", "2020-06-30")))
    expect_equal(sum(got$sequence == "A"), 4L)
  })

  it("gives the same blocks for YYYY-MM as before", {
    got <- count_blocks(data.frame(role = c("A", "B"),
                                   start = c("2016-01", "2019-07"),
                                   end = c("2019-06", "2021-08")))
    expect_equal(as.vector(table(got$sequence)[c("A", "B")]), c(42L, 26L))
  })

  it("labels changes of phase only", {
    got <- count_blocks(data.frame(
      role = c("A", "A", "B"),
      start = c("2020-01", "2021-01", "2022-01"),
      end = c("2020-12", "2021-12", "2022-12")
    ))
    expect_equal(got$transition_labels,
                 format(as.Date("2022-01-01"), "%b %Y"))
  })

  it("refuses a phase that ends before it starts", {
    expect_error(timeline_snake(data.frame(role = "A", start = "2021-05",
                                           end = "2020-01")),
                 "cannot end before it starts")
  })
})

describe("survey input", {
  it("reads factor answers as responses however few the respondents", {
    d <- data.frame(a = factor(c("lo", "hi", "hi"), levels = c("lo", "hi")),
                    b = factor(c("lo", "lo", "hi"), levels = c("lo", "hi")))
    got <- coerce_survey_input(d, NULL, NULL)
    expect_equal(dim(got$counts), c(2L, 2L))
    expect_equal(unname(got$counts), matrix(c(1L, 2L, 2L, 1L), 2, byrow = TRUE))
  })

  it("says when small whole numbers are read as counts", {
    # Six respondents on a 1-5 scale: 6 rows is not more than 2 x 5 levels.
    d <- data.frame(a = c(1L, 2L, 3L, 4L, 5L, 3L), b = c(5L, 4L, 3L, 2L, 1L, 3L))
    expect_message(coerce_survey_input(d, NULL, NULL),
                   "read as a table of counts")
  })

  it("takes levels from every factor column and reports dropped answers", {
    d <- data.frame(a = factor(rep(c("lo", "hi"), 20)),
                    b = factor(rep(c("lo", "mid"), 20)))
    got <- coerce_survey_input(d, NULL, NULL)
    expect_equal(sum(got$counts), 80L)
    expect_setequal(got$levels, c("hi", "lo", "mid"))
    expect_message(coerce_survey_input(d, NULL, c("lo", "hi")),
                   "20 responses outside")
  })

  it("orders numeric text levels as numbers", {
    d <- data.frame(a = as.character(rep(1:10, 3)),
                    b = as.character(rep(1:10, 3)),
                    stringsAsFactors = FALSE)
    expect_equal(coerce_survey_input(d, NULL, NULL)$levels,
                 as.character(1:10))
  })

  it("gives a classed error for a single response level", {
    d <- data.frame(a = rep(3L, 10), b = rep(3L, 10))
    expect_error(draw(survey_snake(d)), class = "snakeplot_one_level")
  })

  it("gives a classed error for NA counts", {
    m <- matrix(c(1, NA, 3, 4), 2, dimnames = list(c("a", "b"), c("x", "y")))
    expect_error(draw(survey_snake(m)), class = "snakeplot_bad_counts")
  })

  it("accepts numeric levels with level_labels", {
    expect_no_error(draw(survey_snake(
      ema_emotions, levels = 1:5,
      level_labels = c("1" = "Never", "5" = "Always")
    )))
  })

  it("finds the caller's variables when faceting inside a function", {
    f <- function() {
      pal <- snake_palette("earth", 5)
      survey_snake(student_survey, facet = TRUE, colors = pal)
    }
    expect_no_error(draw(f()))
  })
})

describe("survey_snake() daily (ESM) ticks", {
  tick_colours <- function(d, sizes, ...) {
    seen <- list()
    testthat::local_mocked_bindings(
      alpha_col = function(col, alpha = 0.5) {
        if (length(col) %in% sizes) seen[[length(seen) + 1L]] <<- col
        col
      }
    )
    draw(survey_snake(d, var = "x", day = "day", ...))
    seen
  }
  # Day 1: 7 answers, all 4; day 2: 13 answers, all 2; day 3: 21, all 3.
  d <- data.frame(day = rep(1:3, c(7, 13, 21)),
                  x = rep(c(4, 2, 3), c(7, 13, 21)))
  pal <- c("#111111", "#222222", "#333333")

  it("colours a tick by the position of its value among the levels", {
    got <- tick_colours(d, c(7, 13, 21), colors = pal)
    by_size <- stats::setNames(lapply(got, unique), lengths(got))
    # levels are 2, 3, 4: value 4 is the third colour, 2 the first.
    expect_equal(by_size[["7"]], pal[3L])
    expect_equal(by_size[["13"]], pal[1L])
    expect_equal(by_size[["21"]], pal[2L])
    expect_false(anyNA(unlist(got)))
  })

  it("moves the ticks with their band when the bands are sorted", {
    # Means are 3 (day 1), 1 (day 2), 2 (day 3): sorted order is 2, 3, 1.
    got <- tick_colours(d, c(7, 13, 21), colors = pal, sort_by = "mean")
    expect_equal(lengths(got), c(13L, 21L, 7L))
  })

  it("names a band after its day, not its rank", {
    seen <- NULL
    testthat::local_mocked_bindings(
      draw_band_labels = function(layout, labels, ...) {
        seen <<- labels
        invisible(NULL)
      }
    )
    draw(survey_snake(d[d$day != 2, ], var = "x", day = "day"))
    expect_true(all(grepl("^Day [13]", seen)))
    expect_false(any(grepl("^Day 2", seen)))
  })
})

describe("facet_snake()", {
  it("gives rows without a group to no panel", {
    seen <- list()
    d <- data.frame(id = c(NA, "a", "a", "b"), v = 1:4)
    draw(facet_snake(d, "id", FUN = function(data, title, ...) {
      seen[[title]] <<- data$v
      graphics::plot.new()
      invisible(NULL)
    }))
    expect_equal(seen, list(a = 2:3, b = 4L))
  })
})

describe("canvas and ruler guards", {
  it("refuses an unnamed margin and leaves par() as it was", {
    grDevices::pdf(NULL)
    on.exit(grDevices::dev.off(), add = TRUE)
    before <- graphics::par("mar", "xpd")
    expect_error(sequence_snake(letters, margin = c(30, 10, 50, 80)),
                 "named numeric vector")
    expect_equal(graphics::par("mar", "xpd"), before)
  })

  it("draws a single tick label", {
    expect_no_error(draw(sequence_snake(letters, tick_labels = "2024")))
  })

  it("keeps an explicit default band_gap on a spiral", {
    expect_no_error(draw(sequence_snake(letters, orientation = "spiral",
                                        band_gap = 18)))
  })
})
