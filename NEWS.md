# swan 0.7.0

## Apple Silicon

* `swan` now runs on macOS arm64.  The pinned 2020 stack has no arm64 wheels
  and cannot be built from source there, so on Apple Silicon `py_require_swan()`
  declares a modern stack instead: a current `numpy`, `scipy` and `pandas`
  with `scikit-learn >= 1.0, < 1.10`, and a build of `SWaN_accel` that
  restores the attributes `scikit-learn` renamed on the calibration
  internals in 1.1 and 1.3.
* Choose explicitly with the `SWAN_PYTHON_STACK` environment variable
  (`"pinned"`, `"modern"` or `"auto"`, the default) before loading the
  package, or with the new `stack` argument to `py_require_swan()` and
  `swan_python_requirements()`.
* On 5 h of the shipped example the two stacks give identical labels for all
  600 windows.  The model itself is bitwise identical: predictions were
  checked against `scikit-learn` 0.23.2 on 902 feature vectors for releases
  1.0.2 through 1.9.0.
* `scikit-learn` 1.10 is excluded, and refused by `SWaN_accel` itself.  From
  1.10 the calibrators are fed `predict_proba`-derived logits rather than the
  `decision_function` scores they were fitted on, which changes predictions
  without raising an error.

# swan 0.6.0

## Breaking changes

* The `conda` helpers are gone: `conda_create_swan()`, `use_swan_condaenv()`
  and `have_swan_condaenv()` have been removed.  `swan` declares its `Python`
  requirements with `reticulate::py_require()` instead, matching the approach
  used in `stepcount` and `asleep`, so the module and its pinned stack are
  resolved on first use with nothing to set up by hand.
* The example data ship as `inst/extdata/73557_subset.rds` rather than
  `73557_subset.csv.gz`, and are read with the new `swan_example_data()`.
  The underlying data are unchanged; the new file is 2.4 MB rather than
  8.1 MB, which brings the package under CRAN's tarball size limit.

## New features

* `swan_example_data()` returns the shipped five hours of raw 80 Hz wrist
  accelerometry as a `data.frame`.
* `swan_python_requirements()` returns the `pip` requirement specifiers `swan`
  declares, for users managing the `Python` environment themselves.

## Improvements

* The `SWaN_accel` requirement is pinned to an exact commit
  (`9047db19`) rather than tracking the upstream default branch, so a user's
  results cannot change without their package version changing.
* `py_require_swan()` now defers to an interpreter you have already chosen.
  If `Python` has been initialized, or `RETICULATE_PYTHON` points at a
  specific interpreter, no `Python` version is requested.  Previously this
  produced a "Python version requirements cannot be changed after Python has
  been initialized" warning at load time.
* `uv`'s build lock files are written to a subdirectory of the session
  temporary directory rather than to `TMPDIR`, so they no longer survive the
  session or show up as detritus in `R CMD check`.
* Examples that need `Python` are wrapped in `\donttest{}`.
* The documentation for `have_swan()`, `swan_check()`, `swan_version()` and
  `unset_reticulate_python()` now documents what each of them returns, rather
  than sharing a single incorrect "called for side effects" value section.
* Added a vignette covering setup, the units question, and the ways in which
  this implementation does not reproduce the NHANES `PAXPREDM` variable.

# swan 0.5.0

* Guarded acceleration units and sampling rate, added `sw_check_units()` and
  `sw_median_svm()`, and moved data standardization onto `actibase`.
* Declared `Python` requirements with `reticulate::py_require()`.
