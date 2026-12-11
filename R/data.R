#' A ramp test
#'
#' The anonymised ramp test that comes with the pyoxynet Python package.
#'
#' @format A data frame with a row per second:
#' \describe{
#'   \item{time}{seconds}
#'   \item{VO2, VCO2}{oxygen uptake and carbon dioxide output, mL/min}
#'   \item{VE}{minute ventilation, L/min}
#'   \item{PetO2, PetCO2}{end-tidal oxygen and carbon dioxide, mmHg}
#'   \item{HR}{heart rate, beats/min}
#' }
#' @source \url{https://github.com/oxynet-cpet/pyoxynet}
"ramp_test"
