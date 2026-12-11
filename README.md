<img src="man/figures/logo.svg" align="right" width="110" alt="The Oxynet duck">

# oxynet

The two ventilatory thresholds, VT1 and VT2, from a cardiopulmonary exercise test (CPET), in R.

oxynet runs the open research models behind the Oxynet papers. They are the models of the Python
package [pyoxynet](https://github.com/oxynet-cpet/pyoxynet), and both packages give the same
thresholds. They run in base R, on your machine, with nothing else to install.

## Install

From GitHub:

```r
install.packages("remotes")
remotes::install_github("oxynet-cpet/oxynet-r")
```

To read metabolic cart files too, add [spiro](https://cran.r-project.org/package=spiro),
[whippr](https://cran.r-project.org/package=whippr) or both:

```r
install.packages(c("spiro", "whippr"))
```

## Quick start

```r
library(oxynet)

found <- find_thresholds(ramp_test)   # the example test that comes with the package
found
#> Ventilatory thresholds, Oxynet research model CNN
#>
#>  threshold time  VO2     VE    HR
#>        VT1  372 2979  81.39 154.3
#>        VT2  550 3656 113.90 177.2
#>
#> time is in seconds, the rest in the units of the test.

plot(found)
```

<img src="man/figures/README-plot.png" width="640" alt="The model's outputs for the moderate, heavy and severe domains over the example test, with VT1 at 372 s and VT2 at 550 s">

`found$thresholds` is a data frame with the two thresholds, and `found$domains` holds the model's
outputs second by second.

## Your own test

From a cart file:

```r
test <- read_cpet("my_test.xlsx")                    # with spiro, or whippr where spiro cannot
ramp <- subset(test, time >= 180 & time <= 900)      # the incremental exercise alone
find_thresholds(ramp)
```

**Keep the incremental exercise only.** Rest at the start and recovery at the end move the thresholds.

If you work with spiro or whippr already, their tables go straight in:

```r
find_thresholds(spiro::spiro("my_test.xlsx"))
find_thresholds(whippr::read_data("my_test.xlsx"))
```

So does any data frame with the columns `time` (in seconds), `VO2`, `VCO2`, `VE`, `PetO2`, `PetCO2`
and, if you have it, `HR`. Any sampling works, breath by breath included, and so do any units: the
values at the thresholds come back in yours.

When no consistent thresholds can be placed, `find_thresholds()` stops and says why.

## The models

| `model =` | What it is | Paper |
|---|---|---|
| `"CNN"`, the default | A convolutional network, fine-tuned on ramp tests | The open version of the CNN in Keir et al. (2026), which may differ from the one evaluated there |
| `"LSTM"` | A recurrent network: one LSTM and one GRU layer | Follows the recurrent approach of Zignoli et al. (2019); not evaluated on its own |

They are frozen: they are not retrained. The evaluation in Keir et al. covered incremental tests in
healthy individuals. The outputs are what the network gives, not calibrated probabilities.

## The hosted Oxynet

[app.oxynet.net](https://app.oxynet.net) is a separate service, with its own, separately trained
models. **Its thresholds differ from this package's, often by tens of seconds.** It reads cart files
as they are, checks the signals, and is also an
[API](https://www.oxynet.net/developers) and an MCP server for AI assistants. API keys are free:
[app.oxynet.net/signup](https://app.oxynet.net/signup). AI agents can start at
[app.oxynet.net/llms.txt](https://app.oxynet.net/llms.txt).

## Citing

If you use the CNN, cite this paper. `citation("oxynet")` gives it in R.

> Keir DA, Zignoli A, Iannetta D, Mattioni Maturana F, Murias JM. AI-Driven Analysis of
> Cardiopulmonary Exercise Tests to Identify Gas Exchange and Ventilatory Thresholds. *Sports
> Medicine*. 2026;56(7):1833-1843.
> [doi:10.1007/s40279-026-02403-w](https://doi.org/10.1007/s40279-026-02403-w)

The LSTM follows Zignoli et al. (2019),
[doi:10.1080/17461391.2019.1587523](https://doi.org/10.1080/17461391.2019.1587523). If spiro or
whippr read your file, cite it too.

## License

MIT, Andrea Zignoli. Research software, not a medical device: its results are for information and do
not replace professional medical advice.
