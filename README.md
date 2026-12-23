
<!-- README.md is generated from README.Rmd. Please edit that file -->

# swan

<!-- badges: start -->

[![R-CMD-check](https://github.com/jhuwit/swan/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/jhuwit/swan/actions/workflows/R-CMD-check.yaml)
[![python-integration](https://github.com/jhuwit/swan/actions/workflows/python-integration.yaml/badge.svg)](https://github.com/jhuwit/swan/actions/workflows/python-integration.yaml)
[![Codecov test
coverage](https://codecov.io/gh/jhuwit/swan/graph/badge.svg)](https://app.codecov.io/gh/jhuwit/swan)
<!-- badges: end -->

The goal of `swan` is to estimate Sleep-wear, Wake-wear, and Non-wear
(‘SWaN’) in wrist-worn accelerometry. It wraps the Python implementation
<https://github.com/binodthapachhetry/SWaN> published in ‘Detecting
Sleep and Nonwear in 24-h Wrist Accelerometer Data from the National
Health and Nutrition Examination Survey’
<https://doi.org/10.1249/MSS.0000000000002973>, and applies it to raw
data (sub-second) to get an estimate of non-wear in 30 second blocks.

The Python requirements are declared with `reticulate::py_require()`
when the package loads, so the module and its pinned `scikit-learn`
0.23.2 stack are installed on first use. Nothing needs to be set up by
hand. If you would rather supply your own interpreter, point
`RETICULATE_PYTHON` at it before loading `swan` and install
`swan_python_requirements()` into it; `swan` will defer to it.

See `vignette("swan")` to get started and `vignette("nhanes")` for the
ways this implementation differs from the NHANES `PAXPREDM` variable.

## Installation

You can install the development version of `swan` like so:

``` r
remotes::install_github("jhuwit/swan")
```

## Example

``` r
library(swan)
df = swan_example_data()
out = swan(df, sample_rate = 80L)
#> Detected acceleration units: g (median SVM = 1.004)
#> Computing features...
#> 13:55:31 Performing window-level classification...
head(out$second_pass)
#> # A tibble: 6 × 27
#>   header_time_stamp   prediction predicted x_domfreq y_domfreq z_domfreq
#>   <dttm>              <chr>          <dbl>     <dbl>     <dbl>     <dbl>
#> 1 2000-01-10 15:00:00 Sleep              1    0         0        20     
#> 2 2000-01-10 15:00:30 Sleep              1    0         0        20     
#> 3 2000-01-10 15:01:00 Sleep              1    0         0        20     
#> 4 2000-01-10 15:01:30 Sleep              1    0         0        20     
#> 5 2000-01-10 15:02:00 Sleep              0    9.37      9.63      0.0333
#> 6 2000-01-10 15:02:30 Sleep              1    0.0333    0.0333    0.0333
#> # ℹ 21 more variables: x_domfreq_power <dbl>, y_domfreq_power <dbl>,
#> #   z_domfreq_power <dbl>, x_totpow <dbl>, y_totpow <dbl>, z_totpow <dbl>,
#> #   ori_x_median <dbl>, ori_y_median <dbl>, ori_z_median <dbl>,
#> #   ori_var_sum <dbl>, ori_range_max <dbl>, smv_energy_sum <dbl>,
#> #   smv_energy_var <dbl>, start_time <dttm>, stop_time <dttm>, prob_wear <dbl>,
#> #   prob_sleep <dbl>, prob_nwear <dbl>, prob_wear_smooth <dbl>,
#> #   prob_sleep_smooth <dbl>, prob_nwear_smooth <dbl>
out$second_pass %>% dplyr::count(prediction)
#> # A tibble: 3 × 2
#>   prediction     n
#>   <chr>      <int>
#> 1 Nonwear      121
#> 2 Sleep        126
#> 3 Wear         353
```

`sample_rate` can be left out, in which case it is estimated from the
timestamps. Input in m/s^2 is detected and converted to gravity, and
input at a rate other than 80 Hz is resampled, because the model and
scaler were fit on 80 Hz data in g.

## How this differs from the NHANES release

`PAXPREDM` in the NHANES 2011–2014 minute files was produced by a
version of SWaN that is **not** the code published on GitHub, so this
package will not reproduce it. From the [CDC analytic
notes](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2013/DataFiles/PAXMIN_H.htm)
and the paper:

- **Idle sleep mode.** NHANES devices had ISM on, and the published
  algorithm first replaces each ISM segment with a copy of the 10
  seconds before it. There is no ISM handling in the released code.
- **Window context.** Step 1 of the published algorithm uses 1.5-minute
  windows, giving prior- and next-minute features. The released code
  uses a single 30-second window.
- **Features.** Table 3 of the paper lists time-domain orientation and
  energy features and no spectral features. The released model uses
  three time-domain features plus nine spectral ones.
- **Smoothing.** The published step 2 uses minimum durations of 3
  minutes (wake) and 10 minutes (sleep, non-wear) with a
  summed-confidence rule. The released second pass uses different
  thresholds and compares bout lengths.
- **Classes.** NHANES reports a fourth category, `unknown` (about
  3.3–3.5% of minutes). This code cannot produce one.
- **Hyperparameters.** The pickled estimator is `C=1000.0` with
  `class_weight={0: 1, 1: 2, 2: 1}`; the paper reports `C=0.001`.

On NHANES participant 73557, this package agrees with `PAXPREDM` on
88.3% of minutes, but finds only 355 of the 743 minutes NHANES calls
sleep, and agreement falls to 55.5% in minutes that are partly in idle
sleep mode.

## Scoring whole recordings

The second pass is a whole-recording smoother: its rules measure
distance to the nearest long sleep and non-wear bouts, so scoring a
recording in pieces does not give the same answer as scoring it whole.
Score whole recordings.

`swan()` takes `last_bout_nonwear`, which defaults to `TRUE` to match
the upstream module. That rule forces the final bout to non-wear
regardless of its own evidence, which is harmless in the upstream
day-wise pipeline because that bout comes from the next day’s context
and is trimmed off, but is a real choice when a whole recording is
scored in one call.
