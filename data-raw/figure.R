# The README's figure, for GitHub's light and dark pages: Rscript data-raw/figure.R
package <- new.env()
for (file in c("R/sysdata.rda", "data/ramp_test.rda")) load(file, package)
for (file in list.files("R", "\\.R$", full.names = TRUE)) sys.source(file, package)
found <- package$find_thresholds(package$ramp_test)

draw <- function(file, ink, paper) {
  # The plot's own greys are for a white page
  plot_in <- eval(parse(text = gsub("grey[24]0", ink, deparse(package$plot.oxynet))), envir = package)
  png(file.path("man/figures", file), width = 1400, height = 800, res = 170, bg = paper)
  par(mar = c(4.5, 4.5, 2.5, 1), fg = ink, col = ink, col.axis = ink, col.lab = ink)
  plot_in(found)
  invisible(dev.off())
}
draw("README-plot.png", "#1f2328", "#ffffff")
draw("README-plot-dark.png", "#d1d7e0", "#0d1117")
