# The second half of parity.py, which runs it: this package against what pyoxynet gave.
args <- commandArgs(TRUE)
from <- args[1]
package <- new.env()
load(file.path(args[2], "R/sysdata.rda"), package)
for (file in list.files(file.path(args[2], "R"), "\\.R$", full.names = TRUE)) sys.source(file, package)

expected <- read.csv(file.path(from, "expected.csv"), stringsAsFactors = FALSE)
expected$refused[is.na(expected$refused)] <- ""
wrong <- character()
worst <- 0
for (i in seq_len(nrow(expected))) {
  want <- expected[i, ]
  say <- function(...) wrong <<- c(wrong, paste0(want$model, " on ", want$file, ": ", ...))
  got <- tryCatch(suppressWarnings(package$find_thresholds(read.csv(file.path(from, want$file)), want$model)),
                  error = conditionMessage)
  if (is.character(got)) {
    if (!nzchar(want$refused)) say("refused (", got, "), and pyoxynet answers")
    next
  }
  if (nzchar(want$refused)) {
    say("answered, and pyoxynet refuses (", want$refused, ")")
    next
  }
  for (vt in 1:2) for (value in c("time", "VO2", "VE", "HR")) {
    w <- want[[paste0("VT", vt, "_", value)]]
    g <- got$thresholds[[value]][vt]
    if (is.na(w) && is.na(g)) next
    if (!isTRUE(abs(w - g) <= if (value == "time") 0 else 1e-6 * max(1, abs(w)))) {
      say("VT", vt, " ", value, " is ", g, ", and pyoxynet gives ", w)
    }
  }
  domains <- read.csv(file.path(from, paste0(want$model, ".", want$file, ".domains")))
  if (nrow(domains) != nrow(got$domains)) {
    say(nrow(got$domains), " rows of outputs, and pyoxynet gives ", nrow(domains))
    next
  }
  for (column in names(domains)) {
    gap <- max(abs(domains[[column]] - got$domains[[column]]) / max(1, abs(domains[[column]])))
    if (column %in% c("moderate", "heavy", "severe")) worst <- max(worst, gap)
    if (!isTRUE(gap < 1e-4)) say(column, " differs by up to ", signif(gap, 3))
  }
}
refused <- sum(nzchar(expected$refused))
cat(nrow(expected), "comparisons,", refused, "of them refusals; largest difference in a model output",
    signif(worst, 2), "\n")
if (length(wrong)) cat("DIFFERENT:\n", paste0("  ", wrong, "\n"), sep = "") else cat("identical thresholds and refusals\n")
quit(status = if (length(wrong)) 1 else 0)
