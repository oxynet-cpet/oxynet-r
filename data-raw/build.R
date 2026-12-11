# The second half of build.py, which runs it: what it took from pyoxynet, as R's own data files.
args <- commandArgs(TRUE)
from <- args[1]
to <- args[2]

index <- read.csv(file.path(from, "weights.csv"), stringsAsFactors = FALSE)
weights <- list()
for (i in seq_len(nrow(index))) {
  dim <- as.integer(strsplit(index$dim[i], "x")[[1]])
  file <- file.path(from, paste0(index$model[i], ".", index$weight[i]))
  values <- readBin(file, "numeric", prod(dim), size = 4, endian = "little")
  weights[[index$model[i]]][[index$weight[i]]] <- if (length(dim) > 1) array(values, dim) else values
}
save(weights, file = file.path(to, "R/sysdata.rda"), compress = "xz", version = 3)

ramp_test <- read.csv(file.path(from, "ramp_test.csv"))
ramp_test[-1] <- round(ramp_test[-1], 4)
save(ramp_test, file = file.path(to, "data/ramp_test.rda"), compress = "xz", version = 3)
