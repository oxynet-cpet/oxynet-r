#' Find VT1 and VT2 in a test
#'
#' Places the two ventilatory thresholds in an incremental cardiopulmonary exercise test, with
#' one of the two frozen research models of the pyoxynet Python package. The same test gives the
#' same thresholds in both packages.
#'
#' The test is put on a one-second grid and each signal is scaled between its lowest and highest
#' value, so units do not change the answer. The model reads 40 seconds at a time and gives
#' three outputs, for the moderate, heavy and severe intensity domains. VT1 is where heavy first
#' overtakes moderate, and VT2 where severe last overtakes heavy, each at the start of the 40
#' seconds in which that happens. The outputs are not calibrated probabilities.
#'
#' An error says why when no thresholds can be placed: the outputs never cross, VT1 would come
#' after VT2 or in the first 40 seconds, a signal is missing or constant, or the test is shorter
#' than 80 seconds.
#'
#' @section Research models:
#' These are open research models, frozen as they are. They are not the models of the hosted
#' Oxynet service at <https://app.oxynet.net>, whose thresholds differ, often by tens of seconds.
#'
#' @param test A data frame with the columns `time` (seconds), `VO2`, `VCO2`, `VE`, `PetO2`,
#'   `PetCO2` and, optionally, `HR`, at any sampling, such as spiro and whippr return. Or the
#'   path to a cart file, which is read with [read_cpet()]. The incremental exercise only,
#'   without rest and recovery.
#' @param model `"CNN"`, the open version of the convolutional network in Keir et al. (2026), which
#'   may differ from the one evaluated there, or `"LSTM"`, a recurrent network no paper has
#'   evaluated.
#' @return An object of class `oxynet`, with `print` and `plot` methods. It is a list of
#'   \describe{
#'     \item{thresholds}{a data frame with a row for VT1 and one for VT2: the `time` in seconds,
#'       and `VO2`, `VE` and `HR` there, in the units of the test}
#'     \item{domains}{a data frame with a row per second: the model's `moderate`, `heavy` and
#'       `severe` outputs, smoothed, for the 40 seconds that end at `time`, and the signals then}
#'     \item{model}{the model used}
#'   }
#' @references
#' Keir DA, Zignoli A, Iannetta D, Mattioni Maturana F, Murias JM. AI-Driven Analysis of
#' Cardiopulmonary Exercise Tests to Identify Gas Exchange and Ventilatory Thresholds. *Sports
#' Medicine*. 2026;56(7):1833-1843. \doi{10.1007/s40279-026-02403-w}
#' @examples
#' found <- find_thresholds(ramp_test)
#' found
#' found$thresholds$VO2
#' plot(found)
#' @export
find_thresholds <- function(test, model = c("CNN", "LSTM")) {
  model <- match.arg(toupper(model), c("CNN", "LSTM"))
  if (is.character(test)) test <- read_cpet(test)
  test <- every_second(cpet_columns(test))
  warn_of_recovery(test)

  # Every 40 s window of the test, from the second row to the last but one, as in pyoxynet
  signals <- c("VO2", "VCO2", "VE", "PetO2", "PetCO2")
  scaled <- vapply(test[signals], function(v) (v - min(v)) / (max(v) - min(v)), numeric(nrow(test)))
  start <- seq_len(nrow(test) - window - 1)
  x <- array(0, c(length(start), window, length(signals)))
  for (second in seq_len(window)) x[, second, ] <- scaled[start + second, ]
  output <- switch(model, CNN = run_cnn(x, weights$CNN), LSTM = run_lstm(x, weights$LSTM))

  time <- test$time[start + 1] + window
  output <- apply(output, 2, function(y) smooth_series(time, y))

  # Which output is which domain is read off the test: moderate leads at the start, severe at the end
  n <- length(start)
  moderate <- which.max(colMeans(output[1:5, ]))
  severe <- which.max(colMeans(output[(n - 4):n, ]))
  heavy <- max(setdiff(1:3, c(moderate, severe)))
  domains <- data.frame(time = time, moderate = output[, moderate], heavy = output[, heavy],
                        severe = output[, severe], test[start + window, signals], row.names = NULL)

  crossings <- list(VT1 = which(domains$heavy >= domains$moderate),
                    VT2 = which(domains$severe <= domains$heavy))
  for (name in names(crossings)) {
    if (!length(crossings[[name]])) {
      stop("The model's outputs never cross where ", name, " would be, so no ", name, " can be ",
           "placed in this test. This happens when a test does not span all three domains, for ",
           "example when it stops before the severe one.", call. = FALSE)
    }
  }
  # Each threshold is at the start of the window in which the outputs cross
  at <- c(crossings$VT1[1], crossings$VT2[length(crossings$VT2)]) - window
  if (any(at < 1)) {
    stop("The model's outputs cross in the first ", window, " s of the test, before it has seen a ",
         "full window, so the threshold cannot be placed.", call. = FALSE)
  }
  seconds <- trunc(time[at])
  if (seconds[1] >= seconds[2]) {
    stop("The model's outputs place VT1 (", seconds[1], " s) at or after VT2 (", seconds[2],
         " s), so the two thresholds are not consistent in this test.", call. = FALSE)
  }

  nearest <- vapply(seconds, function(s) which.min(abs(test$time - s)), integer(1))
  thresholds <- data.frame(threshold = c("VT1", "VT2"), time = seconds,
                           VO2 = smooth_series(time, domains$VO2)[at], VE = domains$VE[at],
                           HR = if (is.null(test$HR)) NA_real_ else test$HR[nearest])
  structure(list(thresholds = thresholds, domains = domains, model = model), class = "oxynet")
}

# The test on a one-second grid: the mean of each second's rows, with the gaps interpolated
every_second <- function(test) {
  test <- test[!is.na(test$time), , drop = FALSE]
  if (!nrow(test)) {
    stop("The test has no rows with a time. `time` must hold seconds, as numbers.", call. = FALSE)
  }
  span <- diff(range(test$time))
  if (span > 6 * 3600) {
    stop("The test lasts ", round(span), " s, more than 6 hours. Is time in milliseconds? It must ",
         "be in seconds.", call. = FALSE)
  }
  test <- test[!duplicated(test$time), , drop = FALSE]
  second <- floor(test$time)
  grid <- factor(second, seq(min(second), max(second)))
  filled <- lapply(test, function(v) {
    v <- as.vector(tapply(v, grid, mean, na.rm = TRUE))
    known <- !is.na(v)
    if (sum(known) < 2) return(rep(NA_real_, length(v)))
    stats::approx(which(known), v[known], seq_along(v), rule = 2)$y
  })
  unusable <- required[vapply(filled[required], function(v) anyNA(v) || max(v) == min(v), logical(1))]
  if (length(unusable)) {
    stop(paste(unusable, collapse = ", "), if (length(unusable) > 1) " are" else " is",
         " empty or constant in this test. The models need all five signals to vary.", call. = FALSE)
  }
  if (nlevels(grid) < 2 * window) {
    stop("The test covers ", nlevels(grid), " s and must cover at least ", 2 * window,
         ". Is time in seconds?", call. = FALSE)
  }
  as.data.frame(filled)
}

# The models expect the test to end at its peak. Recovery after it moves both thresholds.
warn_of_recovery <- function(test) {
  after <- test$time[nrow(test)] - test$time[which.max(smooth_series(test$time, test$VO2))]
  if (after > 120) {
    warning("The test goes on for ", round(after), " s after its VO2 peak. The models were made for ",
            "incremental exercise alone, so the thresholds are unreliable: leave out the recovery.",
            call. = FALSE)
  }
}

# A smoothing spline's first-order relative, as pyoxynet smooths: a tridiagonal system for the slopes
smooth_series <- function(t, y, strength = 100) {
  n <- length(t)
  width <- 0.5 * c(t[2] - t[1], t[3:n] - t[1:(n - 2)], t[n] - t[n - 1])
  off <- -strength / width[-1]
  main <- diff(t) + strength / width[-n] + strength / width[-1]
  slope <- diff(y)
  m <- n - 1
  for (j in seq_len(m - 1)) {
    ratio <- off[j] / main[j]
    main[j + 1] <- main[j + 1] - ratio * off[j]
    slope[j + 1] <- slope[j + 1] - ratio * slope[j]
  }
  slope[m] <- slope[m] / main[m]
  for (j in (m - 1):1) slope[j] <- (slope[j] - off[j] * slope[j + 1]) / main[j]
  cumsum(c(y[1] + strength * slope[1] / width[1], diff(t) * slope))
}

#' @export
print.oxynet <- function(x, ...) {
  cat("Ventilatory thresholds, Oxynet research model ", x$model, "\n\n", sep = "")
  shown <- x$thresholds
  shown[-1] <- lapply(shown[-1], signif, digits = 4)
  if (all(is.na(shown$HR))) shown$HR <- NULL
  print(shown, row.names = FALSE)
  cat("\ntime is in seconds, the rest in the units of the test.\n")
  invisible(x)
}

#' Plot the intensity domains and thresholds
#'
#' Draws the model's three outputs over the test and a line at each threshold. Each output is
#' drawn at the start of the 40 seconds it describes, which is where a threshold is placed.
#'
#' @param x What [find_thresholds()] returned.
#' @param xlab,ylab,main Labels, as in [graphics::plot.default()].
#' @param ... Passed to [graphics::matplot()].
#' @return `x`, invisibly.
#' @examples
#' plot(find_thresholds(ramp_test))
#' @export
plot.oxynet <- function(x, xlab = "Time (s)", ylab = "Model output",
                        main = NULL, ...) {
  names <- c("moderate", "heavy", "severe")
  graphics::matplot(x$domains$time - window, as.matrix(x$domains[names]), type = "l", lty = 1,
                    lwd = 3, col = domain_colours[names], xlab = xlab, ylab = ylab, main = main,
                    ylim = c(0, 1.1), las = 1, bty = "l", ...)
  at <- x$thresholds$time
  graphics::segments(at, 0, at, 1.03, lty = 2, col = "grey40")
  graphics::text(at, 1.08, paste0(x$thresholds$threshold, ": ", at, " s"), cex = 0.85, col = "grey20")
  graphics::legend("bottom", names, col = domain_colours[names], lwd = 3, horiz = TRUE, bty = "n",
                   inset = c(0, 1), xpd = TRUE)
  invisible(x)
}
