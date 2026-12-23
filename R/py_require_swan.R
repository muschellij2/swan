# The upstream fork has no tagged releases, so the requirement is pinned to an
# exact commit.  An unpinned `git+https://...` URL resolves to whatever the
# default branch happens to point at, which would let a user's results change
# without their package versions changing.
swan_commit = function() {
  "9047db1921830d4bfbfeca53316c1e2e4498c1de"
}

swan_requirement = function() {
  paste0("SWaN_accel @ git+https://github.com/muschellij2/SWaN_accel@",
         swan_commit())
}

swan_python_packages = function() {
  c(
    swan_requirement(),
    # The model is a pickled scikit-learn 0.23.2 estimator and will not
    # unpickle under a materially newer scikit-learn, so the stack stays
    # pinned to what it was fit with.
    "scikit-learn==0.23.2",
    "pandas==1.1.3",
    "scipy==1.5.2",
    "numpy==1.19.2"
  )
}

#' Is `reticulate` already pointed at a `Python`?
#'
#' `TRUE` when `Python` has been initialized, or when the user has pointed
#' `reticulate` at a specific interpreter with `RETICULATE_PYTHON`.  In either
#' case `swan` defers to that interpreter rather than asking for one of its
#' own.
#'
#' @param initialized whether `Python` has already been initialized.
#' @param python the value of `RETICULATE_PYTHON`.  Both are arguments so the
#' decision can be tested without having to manipulate a live `Python`.
#'
#' @returns A single logical value.
#' @noRd
swan_python_configured = function(
    initialized = isTRUE(reticulate::py_available()),
    python = Sys.getenv("RETICULATE_PYTHON", unset = "")) {
  if (isTRUE(initialized)) {
    return(TRUE)
  }
  # "managed" is reticulate's own keyword for the ephemeral environment, not a
  # user-chosen interpreter
  nzchar(python) && !identical(tolower(python), "managed")
}

# uv writes its build-backend lock files (uv-setuptools-<hash>.lock) into
# TMPDIR, and leaves them there.  They are harmless, but they sit in the
# directory `R CMD check` scans for detritus.  Pointing TMPDIR at a
# subdirectory of the session temp directory for the duration of the call
# keeps them where R deletes them at the end of the session, rather than
# deleting files in a shared temp directory that may not be ours.
swan_uv_tempdir = function() {
  dir = file.path(tempdir(), "swan-uv")
  if (!dir.exists(dir)) {
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  }
  dir
}

with_swan_tempdir = function(expr) {
  dir = swan_uv_tempdir()
  if (!dir.exists(dir)) {
    return(force(expr))
  }
  vars = c("TMPDIR", "TMP", "TEMP")
  old = Sys.getenv(vars, unset = NA_character_)
  new = as.list(stats::setNames(rep(dir, length(vars)), vars))
  do.call(Sys.setenv, new)
  on.exit({
    set = old[!is.na(old)]
    if (length(set) > 0) {
      do.call(Sys.setenv, as.list(set))
    }
    unset = names(old)[is.na(old)]
    if (length(unset) > 0) {
      Sys.unsetenv(unset)
    }
  }, add = TRUE)
  force(expr)
}

#' Command for `py_require` for `SWaN_accel`
#'
#' Declares the `Python` requirements for `SWaN_accel`.  The module is
#' installed from a pinned commit on 'GitHub', together with the
#' `scikit-learn` 0.23.2 stack the shipped model and scaler were fit with.
#' Called from `.onLoad()`, so in most cases you do not need to call it
#' yourself.
#'
#' If `Python` has already been initialized, or if `RETICULATE_PYTHON` points
#' at a specific interpreter, `swan` uses that interpreter: no version is
#' requested, because `reticulate` cannot change the `Python` version after the
#' fact and requesting one would only emit a warning.  Install
#' [swan_python_requirements()] into that interpreter yourself if you take this
#' route.
#'
#' @param python_version the `Python` version to use.  Defaults to the
#' `SWAN_PYTHON_VERSION` environment variable, or `"3.8"` if it is not set.
#' The pinned `scikit-learn`, `pandas`, `scipy` and `numpy` releases have no
#' wheels for `Python` 3.9 or later.  Ignored when `reticulate` is already
#' pointed at an interpreter.
#' @param ... further arguments to pass to [reticulate::py_require()]
#'
#' @returns `NULL`, invisibly; called for the side effect of declaring the
#' requirements.
#' @seealso [swan_python_requirements()] for the requirements themselves.
#' @export
#' @examples
#' py_require_swan()
py_require_swan = function(
    python_version = Sys.getenv("SWAN_PYTHON_VERSION", "3.8"),
    ...) {
  if (isTRUE(reticulate::py_available())) {
    # requirements cannot be declared once Python is running; the interpreter
    # the user already has is the one we will be using
    return(invisible(NULL))
  }
  if (!nzchar(python_version)) {
    python_version = "3.8"
  }
  if (swan_python_configured()) {
    reticulate::py_require(swan_python_packages(), ...)
    return(invisible(NULL))
  }
  reticulate::py_require(
    swan_python_packages(),
    python_version = python_version,
    ...)
  invisible(NULL)
}

#' `Python` Requirements for `SWaN_accel`
#'
#' The `Python` requirements `swan` declares, as a character vector of `pip`
#' requirement specifiers.  Useful if you are managing the environment
#' yourself rather than letting `reticulate` do it.
#'
#' @returns A character vector of requirement specifiers.
#' @export
#' @examples
#' swan_python_requirements()
swan_python_requirements = function() {
  swan_python_packages()
}
