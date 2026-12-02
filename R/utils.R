#' Parse timestamps from flexible formats
#'
#' Robust date/time parser inspired by tna's \code{parse_time()}. Accepts
#' POSIXct (pass-through), character strings in 40+ formats, or numeric Unix
#' timestamps. Tries each format until one works.
#'
#' @param time Character, numeric, or POSIXct vector.
#' @param custom_format Optional strptime format string to try first.
#' @return POSIXct vector, or \code{NULL} if parsing fails completely.
#' @noRd
parse_time <- function(time, custom_format = NULL) {
  # Already POSIXct — pass through
  if (inherits(time, "POSIXct")) return(time)
  if (inherits(time, "POSIXlt")) return(as.POSIXct(time))

  # Numeric — assume Unix timestamps
  if (is.numeric(time)) {
    # Auto-detect unit: seconds vs milliseconds vs microseconds
    if (all(is.na(time))) return(NULL)
    med <- stats::median(abs(time), na.rm = TRUE)
    if (med > 1e15) {
      return(as.POSIXct(time / 1e6, origin = "1970-01-01"))
    } else if (med > 1e12) {
      return(as.POSIXct(time / 1e3, origin = "1970-01-01"))
    } else {
      return(as.POSIXct(time, origin = "1970-01-01"))
    }
  }

  # Character — try formats
  time <- trimws(as.character(time))

  # Handle empty/NA
  empty <- is.na(time) | !nzchar(time)
  if (all(empty)) return(NULL)

  # A trailing Z marks UTC: when every value carries one, the clock is read in
  # UTC instead of the session's time zone.
  tz <- if (all(grepl("\\d[Zz]$", time[!empty]))) "UTC" else ""
  n_values <- sum(!empty)

  # Strip trailing timezone letters (Z), milliseconds, trailing whitespace
  clean <- gsub("(\\.\\d{1,6})?[Zz]?\\s*$", "", time)

  # Try custom format first

  if (!is.null(custom_format)) {
    parsed <- as.POSIXct(strptime(clean, format = custom_format, tz = tz))
    if (sum(!is.na(parsed)) == n_values) return(parsed)
  }

  # Special case: YYYY-MM → append -01
  is_ym <- grepl("^\\d{4}-\\d{2}$", clean)
  if (any(is_ym)) {
    clean[is_ym] <- paste0(clean[is_ym], "-01")
  }

  # Comprehensive format list (adapted from tna::parse_time)
  formats <- c(
    # With a UTC offset. These come first: strptime() ignores trailing
    # characters, so the plain formats below would match and drop the offset.
    "%Y-%m-%d %H:%M:%S%z", "%Y-%m-%d %H:%M%z",
    "%Y-%m-%dT%H:%M:%S%z", "%Y-%m-%dT%H:%M%z",

    # Standard YYYY-MM-DD with time
    "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M",
    "%Y/%m/%d %H:%M:%S", "%Y/%m/%d %H:%M",
    "%Y.%m.%d %H:%M:%S", "%Y.%m.%d %H:%M",

    # ISO 8601 with T separator
    "%Y-%m-%dT%H:%M:%S", "%Y-%m-%dT%H:%M",

    # Compact (no separators)
    "%Y%m%d%H%M%S", "%Y%m%d%H%M",

    # Day first
    "%d-%m-%Y %H:%M:%S", "%d-%m-%Y %H:%M",
    "%d/%m/%Y %H:%M:%S", "%d/%m/%Y %H:%M",
    "%d.%m.%Y %H:%M:%S", "%d.%m.%Y %H:%M",

    # Month first (US)
    "%m-%d-%Y %H:%M:%S", "%m-%d-%Y %H:%M",
    "%m/%d/%Y %H:%M:%S", "%m/%d/%Y %H:%M",

    # Month names
    "%d %b %Y %H:%M:%S", "%d %b %Y %H:%M",
    "%d %B %Y %H:%M:%S", "%d %B %Y %H:%M",
    "%b %d %Y %H:%M:%S", "%b %d %Y %H:%M",
    "%B %d %Y %H:%M:%S", "%B %d %Y %H:%M",
    "%b %d, %Y %H:%M:%S", "%b %d, %Y %H:%M",
    "%B %d, %Y %H:%M:%S", "%B %d, %Y %H:%M",

    # Date-only formats
    "%Y-%m-%d", "%Y/%m/%d", "%Y.%m.%d",
    "%d-%m-%Y", "%d/%m/%Y", "%d.%m.%Y",
    "%m-%d-%Y", "%m/%d/%Y",
    "%d %b %Y", "%d %B %Y",
    "%b %d %Y", "%B %d %Y",
    "%b %d, %Y", "%B %d, %Y"
  )

  # One format for the whole vector: the first that reads EVERY value with a
  # plausible year. Accepting a format as soon as it read some values took
  # day-first for c("01/13/2024", "02/01/2024") and returned NA and 2 January.
  # If no format reads them all, the one that reads the most is used and the
  # rest stay NA.
  # A loop, not an apply: it stops at the first format that reads everything.
  best <- NULL
  best_ok <- 0L
  for (fmt in formats) {
    parsed <- as.POSIXct(strptime(clean, format = fmt, tz = tz))
    ok <- !is.na(parsed)
    n_ok <- sum(ok)
    if (n_ok == 0L) next
    years <- as.integer(format(parsed[ok], "%Y"))
    if (!all(years >= 1900L & years <= 2100L)) next
    if (n_ok == n_values) return(parsed)
    if (n_ok > best_ok) {
      best <- parsed
      best_ok <- n_ok
    }
  }

  # Last resort: try numeric conversion (maybe stringified Unix timestamps)
  nums <- suppressWarnings(as.numeric(time))
  if (!all(is.na(nums))) {
    med <- stats::median(abs(nums), na.rm = TRUE)
    if (med > 1e15) return(as.POSIXct(nums / 1e6, origin = "1970-01-01")) # nocov
    if (med > 1e12) return(as.POSIXct(nums / 1e3, origin = "1970-01-01")) # nocov
    if (med > 1e8) return(as.POSIXct(nums, origin = "1970-01-01"))
  }

  best
}

#' Format minutes as human-readable duration
#'
#' @param minutes Numeric, duration in minutes.
#' @return Character string like "2h 35m" or "45m".
#' @noRd
format_duration <- function(minutes) {
  stopifnot(is.numeric(minutes), length(minutes) == 1L, minutes >= 0)
  # Round first, then split: 59.6 minutes is "1h 0m", not "60m".
  total <- round(minutes)
  h <- total %/% 60
  m <- total %% 60

  if (h > 0) sprintf("%dh %dm", h, m) else sprintf("%dm", m)
}

#' Convert minutes-from-midnight to clock label
#'
#' @param minutes Numeric, minutes from midnight (0-1440).
#' @return Character like "6AM", "12PM", "9PM"; off the hour, "6:30AM".
#' @noRd
minutes_to_label <- function(minutes) {
  stopifnot(is.numeric(minutes))
  total <- round(minutes) %% 1440
  h <- total %/% 60
  m <- total %% 60
  h12 <- ifelse(h %% 12 == 0, 12, h %% 12)
  suffix <- ifelse(h < 12, "AM", "PM")
  as.character(ifelse(m == 0, sprintf("%d%s", h12, suffix),
                      sprintf("%d:%02d%s", h12, m, suffix)))
}

#' Whole hours inside a time window
#'
#' @param day_start,day_end Window in minutes from midnight.
#' @param by Step in minutes (60 for grid lines, 180 for axis labels).
#' @return Numeric vector of minutes; empty when the window holds no whole
#'   hour (06:10 to 06:50), where `seq()` would stop with "wrong sign".
#' @noRd
hour_marks <- function(day_start, day_end, by = 60) {
  first <- ceiling(day_start / 60) * 60
  last <- floor(day_end / 60) * 60
  if (first > last) return(numeric(0))
  seq(first, last, by = by)
}

#' Net score of each item: share above the middle minus share below it
#'
#' With an odd number of levels the middle one is neutral and counts for
#' neither side; with an even number there is no neutral level and the lower
#' half is set against the upper half.
#'
#' @param counts Numeric matrix, items in rows, levels in columns (low to
#'   high).
#' @return Numeric vector, one value per item, in \code{[-1, 1]}.
#' @noRd
net_score <- function(counts) {
  n_levels <- ncol(counts)
  half <- n_levels %/% 2L
  neg <- rowSums(counts[, seq_len(half), drop = FALSE])
  pos <- rowSums(counts[, n_levels - half + seq_len(half), drop = FALSE])
  (pos - neg) / rowSums(counts)
}

#' Map time value to x-coordinate (horizontal bands)
#'
#' @param time Numeric vector, minutes from midnight.
#' @param day_start Numeric, start of display window.
#' @param day_end Numeric, end of display window.
#' @param x_left Numeric, left edge of band in plot coords.
#' @param x_right Numeric, right edge of band in plot coords.
#' @param direction Character, "ltr" or "rtl".
#' @return Numeric vector of x-coordinates.
#' @noRd
time_to_x <- function(time, day_start, day_end, x_left, x_right,
                      direction = "ltr") {
  frac <- (time - day_start) / (day_end - day_start)
  if (direction == "ltr") {
    x_left + frac * (x_right - x_left)
  } else {
    x_right - frac * (x_right - x_left)
  }
}

#' Map time value to y-coordinate (vertical bands)
#'
#' @param time Numeric vector, minutes from midnight.
#' @param day_start Numeric, start of display window.
#' @param day_end Numeric, end of display window.
#' @param y_top Numeric, top edge of band in plot coords.
#' @param y_bottom Numeric, bottom edge of band in plot coords.
#' @param direction Character, "ttb" (top-to-bottom) or "btt".
#' @return Numeric vector of y-coordinates.
#' @noRd
time_to_y <- function(time, day_start, day_end, y_top, y_bottom,
                      direction = "ttb") {
  frac <- (time - day_start) / (day_end - day_start)
  if (direction == "ttb") {
    y_top + frac * (y_bottom - y_top)
  } else {
    y_bottom - frac * (y_bottom - y_top)
  }
}

#' Validate that a value is a positive number
#'
#' @param x Value to check.
#' @param name Name for error message.
#' @noRd
assert_positive <- function(x, name = deparse(substitute(x))) {
  if (!is.numeric(x) || length(x) != 1L || x <= 0) {
    stop(sprintf("'%s' must be a single positive number, got %s", name,
                 deparse(x)), call. = FALSE)
  }
}

#' Coerce flexible input to a character vector for sequence_snake
#'
#' Accepts a character/factor/integer vector, a data.frame (extracts first
#' character/factor column), a list (unlists), or a single comma-separated
#' string (splits). NAs are dropped with a warning.
#'
#' @param x Input to coerce.
#' @return Character vector of states.
#' @noRd
coerce_sequence_input <- function(x) {
  # Single string: split by comma (with optional spaces)
  if (is.character(x) && length(x) == 1L && grepl(",", x)) {
    x <- trimws(strsplit(x, ",\\s*")[[1L]])
  }

  # Data.frame: extract first character/factor column
  if (is.data.frame(x)) {
    char_cols <- vapply(x, function(col) {
      is.character(col) || is.factor(col)
    }, logical(1))
    if (any(char_cols)) {
      col_idx <- which(char_cols)[1L]
      message(sprintf("Using column '%s' as sequence", names(x)[col_idx]))
      x <- x[[col_idx]]
    } else {
      stop("data.frame has no character or factor column to use as sequence",
           call. = FALSE)
    }
  }

  # List: unlist
  if (is.list(x)) {
    x <- unlist(x)
  }

  x <- as.character(x)

  # Drop NAs with warning
  na_count <- sum(is.na(x))
  if (na_count > 0L) {
    warning(sprintf("Dropped %d NA values from sequence", na_count),
            call. = FALSE)
    x <- x[!is.na(x)]
  }

  if (length(x) < 1L) {
    stop("'sequence' is empty after removing NAs", call. = FALSE)
  }

  x
}

#' Find a column by name, case-insensitive
#'
#' @param df A data.frame.
#' @param candidates Character vector of candidate column names to try.
#' @return The actual column name found, or NULL if none match.
#' @noRd
find_column <- function(df, candidates) {
  nms <- names(df)
  nms_lower <- tolower(nms)
  for (cand in candidates) {
    # Exact match first
    if (cand %in% nms) return(cand)
    # Case-insensitive
    idx <- which(nms_lower == tolower(cand))
    if (length(idx) > 0L) return(nms[idx[1L]])
  }
  NULL
}

#' Coerce input to a data.frame for activity_snake
#'
#' Accepts a bare POSIXct vector, a character vector of timestamp strings,
#' a data.frame (with case-insensitive column matching), or a matrix.
#' @param data POSIXct vector, character vector of timestamps, or data.frame.
#' @return A data.frame suitable for prepare_timestamps / validate_activity_data.
#' @noRd
coerce_activity_input <- function(data) {
  # Bare POSIXct vector
  if (inherits(data, "POSIXt")) {
    return(data.frame(timestamp = data))
  }

  # Character or numeric vector: try to parse as timestamps
  if ((is.character(data) || is.numeric(data)) && length(data) > 0L) {
    parsed <- parse_time(data)
    if (!is.null(parsed) && !all(is.na(parsed))) {
      return(data.frame(timestamp = parsed))
    }
  }

  # Data.frame: case-insensitive column matching
  if (is.data.frame(data)) {
    nms <- names(data)
    nms_lower <- tolower(nms)

    # Map common column name variants to canonical names
    col_map <- list(
      timestamp = c("timestamp", "time", "datetime", "date_time"),
      start     = c("start", "start_time", "begin"),
      end       = c("end", "end_time", "stop"),
      day       = c("day", "date", "weekday"),
      duration  = c("duration", "dur", "length"),
      label     = c("label", "name", "activity", "event", "category")
    )

    # Find and rename columns
    renamed <- FALSE
    for (canonical in names(col_map)) {
      if (canonical %in% nms) next
      for (variant in col_map[[canonical]]) {
        idx <- which(nms_lower == tolower(variant))
        if (length(idx) > 0L) {
          names(data)[idx[1L]] <- canonical
          renamed <- TRUE
          break
        }
      }
    }

    # Auto-detect POSIXct columns if no timestamp/start found
    if (!("timestamp" %in% names(data)) && !("start" %in% names(data))) {
      posix_cols <- vapply(data, inherits, logical(1), what = "POSIXt")
      if (any(posix_cols)) {
        idx <- which(posix_cols)[1L]
        names(data)[idx] <- "timestamp"
      }
    }

    # Try parsing character columns that look like timestamps
    # (do NOT parse numeric columns — they may be minutes-from-midnight)
    for (col in names(data)) {
      if (col %in% c("timestamp", "start", "end") &&
          is.character(data[[col]])) {
        parsed <- parse_time(data[[col]])
        if (!is.null(parsed)) data[[col]] <- parsed
      }
    }
  }

  data
}

#' Coerce input to counts/labels/levels for survey_snake
#'
#' If \code{counts} is a data.frame of raw survey responses (each column is
#' an item, each cell is a response value), auto-tabulate into a counts matrix.
#'
#' @param counts Matrix, data.frame of counts, or data.frame of raw responses.
#' @param labels Character vector or NULL.
#' @param levels Character vector or NULL.
#' @return A list with \code{counts} (matrix), \code{labels}, \code{levels}
#'   and \code{scores}. For raw responses, \code{scores} is an integer matrix
#'   with one row per respondent and one column per item, holding each
#'   response's position in \code{levels} (\code{NA} for a missing response or
#'   a value outside \code{levels}); it keeps the pairing of a respondent's
#'   answers across items, which the counts do not. For counts input,
#'   \code{scores} is \code{NULL}.
#' @noRd
coerce_survey_input <- function(counts, labels, levels) {
  if (is.matrix(counts)) {
    # Auto-generate labels/levels from dimnames if not provided
    if (is.null(labels) && !is.null(rownames(counts))) {
      labels <- rownames(counts)
    }
    if (is.null(levels) && !is.null(colnames(counts))) {
      levels <- colnames(counts)
    }
    return(list(counts = counts, labels = labels, levels = levels,
                scores = NULL))
  }

  if (is.data.frame(counts)) {
    # Check if this looks like raw responses (non-numeric columns, or
    # values that aren't plausible counts — e.g., small integers repeated)
    # Heuristic: if all columns are factors/character/integer with few unique
    # values relative to nrow, treat as raw responses
    is_raw <- vapply(counts, function(col) {
      is.factor(col) || is.character(col) ||
        (is.numeric(col) && length(unique(na.omit(col))) <= 20 &&
         all(col == round(col), na.rm = TRUE))
    }, logical(1))

    n_unique_max <- max(vapply(counts, function(col) {
      length(unique(na.omit(col)))
    }, integer(1)))

    # Factor or character columns can only be responses. Small whole numbers
    # can be either: with few rows they are read as counts, and the reader is
    # told, since ten respondents on a 1-5 scale look the same as a table.
    is_text <- vapply(counts, function(col) {
      is.factor(col) || is.character(col)
    }, logical(1))
    enough_rows <- nrow(counts) > n_unique_max * 2
    if (all(is_raw) && !any(is_text) && !enough_rows) {
      message(sprintf(paste(
        "Note: `counts` read as a table of counts (%d items by %d levels).",
        "If each row is a respondent, pass the answers as factors."),
        nrow(counts), ncol(counts)))
    }

    if (all(is_raw) && (enough_rows || all(is_text))) {
      # Raw responses — tabulate each column
      all_levels <- if (!is.null(levels)) {
        levels
      } else {
        # Factor levels in their own order (all factor columns, not only the
        # first), then any other value seen; without factors, the values
        # sorted, as numbers when they all are ("10" after "9").
        factor_levels <- unique(unlist(lapply(counts, function(col) {
          if (is.factor(col)) base::levels(col) else NULL
        })))
        seen <- unique(unlist(lapply(counts, function(col) {
          as.character(unique(na.omit(col)))
        })))
        if (length(factor_levels)) {
          c(factor_levels, setdiff(seen, factor_levels))
        } else {
          numeric_like <- grepl("^-?[0-9]+(\\.[0-9]+)?$", seen)
          if (all(numeric_like)) seen[order(as.numeric(seen))] else sort(seen)
        }
      }

      # Report NA drop count
      total_na <- sum(vapply(counts, function(col) sum(is.na(col)),
                             integer(1)))
      if (total_na > 0L) {
        message(sprintf("Note: %d NA responses excluded from tabulation",
                        total_na))
      }

      # Responses that are not one of `levels` cannot be placed; say so.
      n_outside <- sum(vapply(counts, function(col) {
        sum(!is.na(col) & !(as.character(col) %in% as.character(all_levels)))
      }, integer(1)))
      if (n_outside > 0L) {
        message(sprintf("Note: %d responses outside `levels` excluded",
                        n_outside))
      }

      # matrix(), not t(vapply()): with one level vapply() returns a vector
      # and the table would come out one row wide.
      count_mat <- matrix(
        unlist(lapply(counts, function(col) {
          as.integer(table(factor(col, levels = all_levels)))
        })),
        nrow = ncol(counts), byrow = TRUE
      )

      auto_labels <- if (!is.null(labels)) {
        labels
      } else {
        nms <- names(counts)
        paste0(nms, " (n=", rowSums(count_mat), ")")
      }

      # Respondent x item level positions, kept for statistics that need
      # the pairing of answers within a respondent (item correlations)
      scores <- vapply(counts, function(col) {
        match(as.character(col), all_levels)
      }, integer(nrow(counts)))
      scores <- matrix(scores, nrow = nrow(counts),
                       dimnames = list(NULL, names(counts)))

      return(list(counts = count_mat, labels = auto_labels,
                  levels = all_levels, scores = scores))
    }

    # Otherwise treat as a counts data.frame — coerce to matrix
    mat <- as.matrix(counts)
    if (is.null(labels) && !is.null(rownames(counts))) {
      labels <- rownames(counts)
    }
    if (is.null(levels) && !is.null(colnames(counts))) {
      levels <- colnames(counts)
    }
    return(list(counts = mat, labels = labels, levels = levels,
                scores = NULL))
  }

  list(counts = counts, labels = labels, levels = levels, scores = NULL) # nocov
}

#' Calendar date of a date-time in its own time zone
#'
#' \code{as.Date()} on a POSIXct converts through UTC unless \code{tz} is
#' given, so a local midnight east of UTC becomes the previous day. Formatting
#' first keeps the calendar date of the time zone the date-time is in (its
#' \code{tzone} attribute, else the session time zone).
#'
#' @param x A POSIXct or POSIXlt vector.
#' @return A Date vector of the same length.
#' @noRd
.local_date <- function(x) {
  stopifnot("`x` must be a date-time (POSIXt)" = inherits(x, "POSIXt"))
  as.Date(format(x, "%Y-%m-%d"))
}

#' Save the session's random number state
#'
#' Records \code{.Random.seed} (or its absence) so a function that seeds the
#' generator can put the caller's state back with
#' \code{on.exit(restore(), add = TRUE)}.
#'
#' @return A function of no arguments that restores the recorded state.
#' @noRd
.save_rng <- function() {
  env <- globalenv()
  had_seed <- exists(".Random.seed", envir = env, inherits = FALSE)
  old_seed <- if (had_seed) get(".Random.seed", envir = env, inherits = FALSE)
  function() {
    if (had_seed) {
      assign(".Random.seed", old_seed, envir = env)
    } else if (exists(".Random.seed", envir = env, inherits = FALSE)) {
      rm(".Random.seed", envir = env)
    }
    invisible(NULL)
  }
}

#' Pearson correlations between adjacent items
#'
#' Correlates each pair of items joined by a U-turn, using the respondents
#' who answered both items (pairwise-complete observations).
#'
#' @param scores Respondent x item matrix of level positions, as returned in
#'   \code{coerce_survey_input()$scores}, with columns in band order.
#' @param from,to Integer vectors of column indices, one pair per arc.
#' @return A data.frame with one row per arc and columns \code{from},
#'   \code{to} (item names, the column names of \code{scores}), \code{r} (Pearson correlation; \code{NA} when
#'   fewer than three respondents answered both items or either item is
#'   constant among them) and \code{n} (respondents who answered both).
#' @noRd
.adjacent_correlations <- function(scores, from, to) {
  stopifnot(
    "`scores` must be a numeric matrix" = is.matrix(scores) &&
      is.numeric(scores),
    "`from` and `to` must have equal length" = length(from) == length(to)
  )
  stats_by_arc <- vapply(seq_along(from), function(a) {
    x <- scores[, from[a]]
    y <- scores[, to[a]]
    both <- !is.na(x) & !is.na(y)
    n <- sum(both)
    x <- x[both]
    y <- y[both]
    r <- if (n >= 3L && stats::sd(x) > 0 && stats::sd(y) > 0) {
      stats::cor(x, y)
    } else {
      NA_real_
    }
    c(r = r, n = n)
  }, c(r = 0, n = 0))
  items <- colnames(scores)
  data.frame(from = items[from], to = items[to],
             r = stats_by_arc["r", ],
             n = as.integer(stats_by_arc["n", ]),
             stringsAsFactors = FALSE)
}

#' Convert timestamp data to activity data format
#'
#' Detects POSIXt columns and converts to day/start/duration format.
#'
#' @param data A data.frame with a timestamp or POSIXt start column.
#' @param day_format strftime format for day labels. NULL = auto-detect.
#' @return Converted data.frame with day, start, duration columns,
#'   or NULL if no timestamps detected.
#' @noRd
prepare_timestamps <- function(data, day_format = NULL) {
  # Find the timestamp column (case-insensitive)
  ts_col <- NULL
  for (cand in c("timestamp", "start")) {
    found <- find_column(data, cand)
    if (!is.null(found) && inherits(data[[found]], "POSIXt")) {
      ts_col <- found
      break
    }
  }
  if (is.null(ts_col)) return(NULL)

  ts <- data[[ts_col]]
  dates <- .local_date(ts)

  # Day labels: auto-detect or use provided format
  if (is.null(day_format)) {
    # Weekday names only while they tell the days apart: two Mondays would
    # otherwise share one band.
    days <- unique(dates)
    day_format <- if (anyDuplicated(format(days, "%a")) == 0L) {
      "%a"
    } else {
      "%Y-%m-%d"
    }
  }
  day_labels <- format(ts, day_format)

  # Minutes from midnight
  h <- as.numeric(format(ts, "%H"))
  m <- as.numeric(format(ts, "%M"))
  s <- as.numeric(format(ts, "%S"))
  start_mins <- h * 60 + m + s / 60

  # Duration
  duration <- if ("end" %in% names(data) && inherits(data$end, "POSIXt")) {
    as.numeric(difftime(data$end, ts, units = "mins"))
  } else if ("duration" %in% names(data) && is.numeric(data$duration)) {
    data$duration
  } else {
    rep(0, nrow(data))
  }

  # Preserve day order by first occurrence
  unique_days <- unique(day_labels)
  result <- data.frame(
    day      = factor(day_labels, levels = unique_days),
    start    = start_mins,
    duration = duration,
    stringsAsFactors = FALSE
  )
  if ("label" %in% names(data)) result$label <- data$label
  result
}

#' Validate activity data
#'
#' @param data A data.frame with columns day, start, duration.
#' @return The validated data.frame (day converted to factor if needed).
#' @noRd
validate_activity_data <- function(data) {
  if (!is.data.frame(data)) {
    stop("'data' must be a data.frame with columns: day, start, duration",
         call. = FALSE)
  }
  # Case-insensitive column resolution
  required <- c("day", "start", "duration")
  nms <- names(data)
  nms_lower <- tolower(nms)
  for (req in required) {
    if (!(req %in% nms)) {
      idx <- which(nms_lower == req)
      if (length(idx) > 0L) {
        names(data)[idx[1L]] <- req
      }
    }
  }

  missing_cols <- setdiff(required, names(data))
  if (length(missing_cols) > 0) {
    stop(sprintf("'data' is missing columns: %s",
                 paste(missing_cols, collapse = ", ")), call. = FALSE)
  }
  if (!is.numeric(data$start)) stop("'start' must be numeric", call. = FALSE)
  if (!is.numeric(data$duration)) {
    stop("'duration' must be numeric", call. = FALSE)
  }
  if (any(data$duration < 0, na.rm = TRUE)) {
    stop("'duration' must be non-negative", call. = FALSE)
  }
  if (!is.factor(data$day)) {
    data$day <- factor(data$day, levels = unique(data$day))
  }
  data
}

#' Validate survey data inputs
#'
#' @param counts Matrix of response counts (rows=items, cols=levels).
#' @param labels Character vector of item labels.
#' @param levels Character vector of level labels.
#' @return Invisible NULL (stops on error).
#' @noRd
validate_survey_data <- function(counts, labels, levels) {
  if (!is.matrix(counts)) {
    if (is.data.frame(counts)) {
      counts <- as.matrix(counts)
    } else {
      stop("'counts' must be a matrix or data.frame", call. = FALSE)
    }
  }
  if (!is.numeric(counts)) stop("'counts' must be numeric", call. = FALSE)
  if (anyNA(counts) || any(counts < 0)) {
    stop(errorCondition("'counts' must hold no NA and no negative value",
                        class = "snakeplot_bad_counts", call = NULL))
  }
  if (ncol(counts) < 2L) {
    stop(errorCondition(
      "A survey plot needs at least two response levels; the data hold one.",
      class = "snakeplot_one_level", call = NULL))
  }
  if (nrow(counts) != length(labels)) {
    stop(sprintf("nrow(counts) = %d but length(labels) = %d; must match",
                 nrow(counts), length(labels)), call. = FALSE)
  }
  if (ncol(counts) != length(levels)) {
    stop(sprintf("ncol(counts) = %d but length(levels) = %d; must match",
                 ncol(counts), length(levels)), call. = FALSE)
  }
  invisible(NULL)
}
