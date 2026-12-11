library(oxynet)

fails <- function(expr, saying) {
  said <- tryCatch({ expr; "nothing: it did not fail" }, error = conditionMessage)
  if (!grepl(saying, said)) stop("expected an error saying '", saying, "', got: ", said)
}

# The same thresholds as pyoxynet, both models (data-raw/build.py wrote the reference)
reference <- read.csv("reference.csv")
for (model in c("CNN", "LSTM")) {
  got <- find_thresholds(ramp_test, model)$thresholds
  want <- reference[reference$model == model, ]
  stopifnot(identical(got$threshold, want$threshold), got$time == want$time,
            all.equal(got[c("VO2", "VE", "HR")], want[c("VO2", "VE", "HR")],
                      tolerance = 1e-5, check.attributes = FALSE))
}
cnn <- find_thresholds(ramp_test)
stopifnot(inherits(cnn, "oxynet"), cnn$model == "CNN", identical(cnn, find_thresholds(ramp_test, "cnn")))

# A line is drawn where the outputs it separates cross: a threshold is the start of its window
at <- match(cnn$thresholds$time, trunc(cnn$domains$time - 40))
stopifnot(cnn$domains$heavy[at[1]] >= cnn$domains$moderate[at[1]],
          cnn$domains$heavy[at[1] - 1] < cnn$domains$moderate[at[1] - 1])

# Columns under the names of pyoxynet, and of a cart in German
renamed <- function(names) find_thresholds(setNames(ramp_test, names))
stopifnot(
  identical(cnn, renamed(c("time", "VO2_I", "VCO2_I", "VE_I", "PetO2_I", "PetCO2_I", "HR_I"))),
  identical(cnn, renamed(c("t", "V'O2 (STPD)", "V'CO2", "V'E (BTPS)", "PetO2", "PetCO2", "HF"))))
# A per-kilogram column is never taken for the absolute one
fails(renamed(c("time", "VO2/kg", "VCO2", "VE", "PetO2", "PetCO2", "HR")), "no VO2 column")

# Units do not matter, and neither do rows out of order, rows without a time or cells that are not numbers
litres <- transform(ramp_test, VO2 = VO2 / 1000)
stopifnot(identical(find_thresholds(litres)$thresholds$time, cnn$thresholds$time),
          identical(find_thresholds(ramp_test[sample(nrow(ramp_test)), ]), cnn))
units <- rbind(c("s", rep("mL/min", 6)), as.data.frame(lapply(ramp_test, as.character), stringsAsFactors = FALSE))
stopifnot(all.equal(find_thresholds(units)$thresholds, cnn$thresholds))
stopifnot(all(is.na(find_thresholds(ramp_test[names(ramp_test) != "HR"])$thresholds$HR)))

# What cannot be used is refused, with the reason
fails(find_thresholds(1:10), "must be a data frame")
fails(find_thresholds(ramp_test[names(ramp_test) != "PetO2"]), "no PetO2 column")
fails(find_thresholds(ramp_test[0, ]), "no rows with a time")
fails(find_thresholds(ramp_test[1:60, ]), "at least 80")
fails(find_thresholds(transform(ramp_test, VE = 20)), "VE is empty or constant")
fails(find_thresholds(transform(ramp_test, VE = NA, VCO2 = 1)), "VCO2, VE are empty or constant")
fails(find_thresholds(transform(ramp_test, time = time * 1000)), "milliseconds")
fails(find_thresholds(ramp_test[ramp_test$time < 250, ]), "never cross|not consistent|first 40 s")
fails(find_thresholds(ramp_test, "TCN"), "should be one of")
fails(find_thresholds("nothing.xlsx"), "no file")

# Recovery left in is warned of
end <- max(ramp_test$time)
recovery <- ramp_test[nrow(ramp_test):1, ]
recovery$time <- end + seq_len(nrow(recovery))
warned <- FALSE
try(withCallingHandlers(find_thresholds(rbind(ramp_test, recovery)), warning = function(w) {
  warned <<- grepl("after its VO2 peak", conditionMessage(w))
  invokeRestart("muffleWarning")
}), silent = TRUE)
stopifnot(warned)

stopifnot(any(grepl("VT1", capture.output(print(cnn)))))
pdf(NULL)
plot(cnn)
invisible(dev.off())
