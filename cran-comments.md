## Test environments

* local macOS, R 4.4.0
* GitHub Actions: macOS (release), Windows (release),
  Ubuntu (devel, release, oldrel-1)

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

## Notes for the reviewer

This package wraps a Python module. The Python requirements are declared with
`reticulate::py_require()` and are resolved by `reticulate` on first use, in
the same way as the CRAN packages `stepcount` and `asleep`.

Nothing is downloaded at install or load time: `.onLoad()` only declares the
requirements. Every example and test that would reach Python is guarded by
`swan_check()`, which returns `FALSE` rather than erroring when no Python is
available, and the Python-dependent examples are additionally wrapped in
`\donttest{}`. On a machine without Python they are skipped.

If a user has already initialized Python, or has pointed `RETICULATE_PYTHON`
at a specific interpreter, the package defers to that interpreter and does not
request one of its own.
