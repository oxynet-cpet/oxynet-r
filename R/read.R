#' Read a metabolic cart file
#'
#' Reads a file as the cart exported it, through the spiro package or, where spiro cannot, the
#' whippr package. At least one of the two must be installed:
#' `install.packages(c("spiro", "whippr"))`.
#'
#' Only the columns the models need, and heart rate, are kept, so a subject's details in the
#' file go no further.
#'
#' @section Give the models the exercise only:
#' A cart file usually holds rest and recovery too, and the models were made for the incremental
#' exercise alone. Keep that part before looking for thresholds, as in the example.
#'
#' @param file Path to the file. What can be read is what spiro and whippr read.
#' @return A data frame with one row per breath (or per row of the file): `time` in seconds,
#'   `VO2`, `VCO2`, `VE`, `PetO2`, `PetCO2` and, if the file has it, `HR`.
#' @seealso [find_thresholds()]
#' @examples
#' # whippr comes with a COSMED file
#' if (requireNamespace("whippr", quietly = TRUE)) {
#'   file <- system.file("ramp_cosmed.xlsx", package = "whippr")
#'   if (nzchar(file)) {
#'     test <- read_cpet(file)
#'     find_thresholds(subset(test, time <= 900))
#'   }
#' }
#' @export
read_cpet <- function(file) {
  if (!is.character(file) || length(file) != 1 || !file.exists(file)) {
    stop("There is no file at ", paste(file, collapse = ", "), ".", call. = FALSE)
  }
  readers <- list(
    spiro = function() spiro::spiro_raw(file),
    whippr = function() whippr::read_data(file)
  )
  installed <- vapply(names(readers), requireNamespace, logical(1), quietly = TRUE)
  if (!any(installed)) {
    stop("Reading a cart file needs the spiro or the whippr package: ",
         "install.packages(c(\"spiro\", \"whippr\")).", call. = FALSE)
  }
  failed <- character()
  for (reader in names(readers)[installed]) {
    test <- tryCatch(cpet_columns(readers[[reader]]()), error = function(e) conditionMessage(e))
    empty <- if (is.character(test)) test else {
      none <- vapply(test[required], function(v) all(is.na(v)), logical(1))
      if (any(none)) paste("no values for", paste(required[none], collapse = ", ")) else ""
    }
    if (!nzchar(empty)) {
      message("Read with ", reader, ".")
      return(test)
    }
    failed <- c(failed, paste0("  ", reader, ": ", empty))
  }
  missing <- names(readers)[!installed]
  stop("Could not read ", basename(file), ".\n", paste(failed, collapse = "\n"),
       if (length(missing)) paste0("\n  ", missing, ": not installed, and may read it"), call. = FALSE)
}

# Every name a column goes by, compared in lower case with brackets and punctuation dropped, so
# "V'O2 (STPD)" is "vo2" and "VO2/kg" is not. The names ending in i are pyoxynet's (VO2_I).
column_names <- list(
  time = c("time", "t"), VO2 = c("vo2i", "vo2"), VCO2 = c("vco2i", "vco2"), VE = c("vei", "ve"),
  PetO2 = c("peto2i", "peto2"), PetCO2 = c("petco2i", "petco2"), HR = c("hri", "hr", "hf")
)
required <- setdiff(names(column_names), "HR")

# The columns the models need, as numbers, under this package's names
cpet_columns <- function(test) {
  if (!is.data.frame(test)) {
    stop("`test` must be a data frame, or the path to a cart file.", call. = FALSE)
  }
  given <- gsub("[^a-z0-9]", "", tolower(gsub("\\(.*?\\)|\\[.*?\\]", "", names(test))))
  at <- vapply(column_names, function(known) {
    found <- match(known, given)
    found[!is.na(found)][1]
  }, integer(1))
  absent <- required[is.na(at[required])]
  if (length(absent)) {
    stop("The test has no ", paste(absent, collapse = ", "), " column. It needs time (s), VO2, ",
         "VCO2, VE, PetO2, PetCO2 and, optionally, HR.", call. = FALSE)
  }
  at <- at[!is.na(at)]
  columns <- lapply(at, function(j) {
    v <- test[[j]]
    suppressWarnings(as.numeric(if (is.factor(v)) as.character(v) else v))
  })
  as.data.frame(columns)
}
