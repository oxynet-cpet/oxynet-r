# Cart files, through spiro and whippr: run where they are installed
library(oxynet)

file <- if (requireNamespace("whippr", quietly = TRUE)) system.file("ramp_cosmed.xlsx", package = "whippr") else ""
if (nzchar(file)) {
  test <- read_cpet(file)
  stopifnot(identical(names(test), c("time", "VO2", "VCO2", "VE", "PetO2", "PetCO2", "HR")))
  found <- find_thresholds(subset(test, time <= 900))$thresholds
  # The packages' own tables go straight in. spiro leaves out a file's first row, so the two
  # readings of one test may be a second or two apart.
  near <- function(table) all(abs(find_thresholds(table)$thresholds$time - found$time) <= 2)
  stopifnot(near(subset(whippr::read_data(file), t <= 900)))
  if (requireNamespace("spiro", quietly = TRUE)) {
    stopifnot(near(subset(spiro::spiro_raw(file), time <= 900)), near(subset(spiro::spiro(file), time <= 900)))
  }
  # A file spiro does not know is read by whippr
  cortex <- system.file("step_cortex.xlsx", package = "whippr")
  if (nzchar(cortex)) stopifnot(nrow(read_cpet(cortex)) > 100)
}

# A file neither can read says what each said
text <- tempfile(fileext = ".csv")
writeLines("not,a,test\n1,2,3", text)
said <- tryCatch(read_cpet(text), error = conditionMessage)
stopifnot(grepl("Could not read|needs the spiro", said))
