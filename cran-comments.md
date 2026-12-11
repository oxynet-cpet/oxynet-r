## Submission

This is a new package.

## Test environments

* Local: macOS 26.4, R 4.5.2
* GitHub Actions: Ubuntu (R devel, release and the previous release), Windows (release), macOS (release)

## R CMD check results

0 errors | 0 warnings | 1 note

* New submission.

## Notes for the reviewer

* 'spiro' and 'whippr' are suggested, and used only where they are installed. The package and its
  tests also pass with neither.
* R/sysdata.rda holds the weights of the two published models. They are plain arrays of numbers,
  which the R code in R/models.R multiplies and adds. Nothing is downloaded or compiled.
