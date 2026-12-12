<div align="center">
  <img src="man/figures/logo.svg" alt="The Oxynet duck" width="112">
  <h1>oxynet for R</h1>
  <p>Find the ventilatory thresholds, VT1 and VT2, in a cardiopulmonary exercise test (CPET).</p>
  <p>
    <a href="https://github.com/oxynet-cpet/oxynet-r/actions/workflows/check.yml"><img src="https://github.com/oxynet-cpet/oxynet-r/actions/workflows/check.yml/badge.svg" alt="R CMD check"></a>
    <a href="https://github.com/oxynet-cpet/oxynet-r/blob/main/LICENSE.md"><img src="https://img.shields.io/badge/license-MIT-00dc82" alt="MIT License"></a>
    <a href="https://doi.org/10.1007/s40279-026-02403-w"><img src="https://img.shields.io/badge/paper-Keir%20et%20al.%202026-155799" alt="Paper: Keir et al. 2026"></a>
  </p>
  <p>
    <a href="https://www.oxynet.net"><strong>oxynet.net</strong></a>
    ·
    <a href="https://www.oxynet.net/developers/r">R guide</a>
    ·
    <a href="https://github.com/oxynet-cpet/pyoxynet">Python package</a>
    ·
    <a href="https://github.com/oxynet-cpet/oxynet-r/issues">Report a problem</a>
  </p>
</div>

Give oxynet a test and it places the two thresholds, with pyoxynet's open research models, built on
the methods of the Oxynet papers. It runs on your own computer and needs nothing but R. The Python package
[pyoxynet](https://github.com/oxynet-cpet/pyoxynet) has the same models and gives the same thresholds.

## Quick start

```r
install.packages("remotes")
remotes::install_github("oxynet-cpet/oxynet-r")
```

```r
library(oxynet)

# An example test comes with the package
found <- find_thresholds(ramp_test)
found
#>  threshold time  VO2     VE    HR
#>        VT1  372 2979  81.39 154.3
#>        VT2  550 3656 113.90 177.2

plot(found)
```

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="man/figures/README-plot-dark.png">
    <img src="man/figures/README-plot.png" width="700" alt="The model's outputs for the moderate, heavy and severe domains over the example test, with VT1 at 372 s and VT2 at 550 s">
  </picture>
</p>

The model follows three intensity domains through the test. VT1 is where heavy first overtakes
moderate, and VT2 is where severe last overtakes heavy.

## Your own test

### From a metabolic cart

```r
install.packages(c("spiro", "whippr"))
```

```r
test <- read_cpet("my_test.xlsx")

# The incremental exercise alone
ramp <- subset(test, time >= 180 & time <= 900)
find_thresholds(ramp)
```

> **Keep the incremental exercise only.** Rest at the start and recovery at the end move the
> thresholds.

`read_cpet()` leaves the reading to two other R packages, and uses whichever of them can read the file:

| Package | Reads |
|---|---|
| [spiro](https://cran.r-project.org/package=spiro) | COSMED, CORTEX, Vyntus and ZAN exports |
| [whippr](https://cran.r-project.org/package=whippr) | Tables from other carts, by their layout |

Working with one of them already? Its tables go straight in:
`find_thresholds(whippr::read_data("my_test.xlsx"))`.

### From a table

Any data frame with these columns will do, at any sampling, breath by breath included:

| Column | Signal |
|---|---|
| `time` | seconds from the start of the test |
| `VO2`, `VCO2` | oxygen uptake and carbon dioxide output |
| `VE` | minute ventilation |
| `PetO2`, `PetCO2` | end-tidal oxygen and carbon dioxide |
| `HR` | heart rate, optional: it is only reported at the thresholds |

Use any units. The values at the thresholds come back in yours.

### What comes back

| Ask for | You get |
|---|---|
| `found$thresholds` | a data frame with VT1 and VT2: the time, and VO2, VE and HR there |
| `found$domains` | the model's outputs, second by second |
| `plot(found)` | the figure above |

When no consistent thresholds can be placed, `find_thresholds()` stops and says why.

## The models

| `model =` | What it is | Paper |
|---|---|---|
| `"CNN"`, the default | A convolutional network, fine-tuned on ramp tests | The open version of the CNN in Keir et al. (2026), which may differ from the one evaluated there |
| `"LSTM"` | A recurrent network: one LSTM and one GRU layer | Follows the recurrent approach of Zignoli et al. (2019); not evaluated on its own |

Both are frozen: they are not retrained. The evaluation in Keir et al. covered incremental tests in
healthy individuals. The outputs are what the network gives, not calibrated probabilities.

**The Oxynet app has other models.** [app.oxynet.net](https://app.oxynet.net) is a separate service,
with its own, separately trained models, and its thresholds often differ from these by tens of
seconds. It reads cart files as they are, checks the signals, and is also an
[API](https://www.oxynet.net/developers) and an MCP server for AI assistants, with
[free keys](https://app.oxynet.net/signup). AI agents can start at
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

[MIT](https://github.com/oxynet-cpet/oxynet-r/blob/main/LICENSE.md), Andrea Zignoli. Research software, not a
medical device: its results are for information and do not replace professional medical advice.
