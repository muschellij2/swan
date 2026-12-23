# The upstream fork has no tagged releases, so the requirement is pinned to an
# exact commit.  An unpinned `git+https://...` URL resolves to whatever the
# default branch happens to point at, which would let a user's results change
# without their package versions changing.
swan_commit = function(stack = c("pinned", "modern")) {
  stack = match.arg(stack)
  switch(
    stack,
    pinned = "9047db1921830d4bfbfeca53316c1e2e4498c1de",
    modern = "1f6347fddea5d6149bfa20687d3c6df9cc734417")
}

swan_requirement = function(stack = c("pinned", "modern")) {
  paste0("SWaN_accel @ git+https://github.com/muschellij2/SWaN_accel@",
         swan_commit(stack))
}

#' Is this a platform the pinned stack cannot be installed on?
#'
#' The pinned 2020 releases have no wheels for macOS on Apple Silicon
#' (arm64), and building them from source fails: `pandas` 1.1.3 needs
#' `numpy` 1.17.3 to build, and that cannot build under a current
#' `setuptools`, which has removed the legacy `distutils` compiler modules it
#' imports.  On such a platform the pinned stack is not an option at all.
#'
#' @returns A single logical value.
#' @noRd
swan_pinned_stack_unavailable = function(
    sysname = Sys.info()[["sysname"]],
    machine = Sys.info()[["machine"]]) {
  identical(sysname, "Darwin") && grepl("^arm", tolower(machine))
}

#' Which `Python` stack should be declared?
#'
#' @returns `"pinned"` or `"modern"`.
#' @noRd
swan_stack = function(stack = Sys.getenv("SWAN_PYTHON_STACK", "auto")) {
  if (!nzchar(stack)) {
    stack = "auto"
  }
  stack = match.arg(stack, c("auto", "pinned", "modern"))
  if (!identical(stack, "auto")) {
    return(stack)
  }
  if (swan_pinned_stack_unavailable()) "modern" else "pinned"
}

swan_python_packages = function(stack = c("pinned", "modern")) {
  stack = match.arg(stack)
  if (identical(stack, "pinned")) {
    return(c(
      swan_requirement("pinned"),
      # The model is a pickled scikit-learn 0.23.2 estimator.  These are the
      # releases it was fit with, and the ones it has always been run on.
      "scikit-learn==0.23.2",
      "pandas==1.1.3",
      "scipy==1.5.2",
      "numpy==1.19.2"
    ))
  }
  c(
    swan_requirement("modern"),
    # scikit-learn renamed attributes on the calibration internals in 1.1 and
    # 1.3; the modern SWaN_accel restores them, and predictions are bitwise
    # identical to 0.23.2 up to and including 1.9.  1.10 changed which
    # response method feeds the calibrators and silently changes the answers,
    # so it is excluded here and refused by SWaN_accel itself.
    "scikit-learn>=1.0,<1.10",
    "pandas",
    "scipy",
    "numpy"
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
#' Choose the stack before the package loads: set `SWAN_PYTHON_STACK`, then
#' `library(swan)`.  `reticulate::py_require()` accumulates requirements, so
#' calling this function again with the other stack in the same session asks
#' for both at once -- `scikit-learn==0.23.2` and `scikit-learn>=1.0,<1.10` --
#' which cannot be satisfied.  Restart R to change your mind.
#'
#' If `Python` has already been initialized, or if `RETICULATE_PYTHON` points
#' at a specific interpreter, `swan` uses that interpreter: no version is
#' requested, because `reticulate` cannot change the `Python` version after the
#' fact and requesting one would only emit a warning.  Install
#' [swan_python_requirements()] into that interpreter yourself if you take this
#' route.
#'
#' @param python_version the `Python` version to use.  Defaults to the
#' `SWAN_PYTHON_VERSION` environment variable; if that is unset, `"3.8"` for
#' the pinned stack (its releases have no wheels for `Python` 3.9 or later)
#' and `"3.12"` for the modern one.  Ignored when `reticulate` is already
#' pointed at an interpreter.
#' @param stack which `Python` stack to declare.  `"pinned"` is the 2020
#' stack the model was fit with.  `"modern"` is a current `numpy`, `scipy`,
#' `pandas` and `scikit-learn` (< 1.10), with a build of `SWaN_accel` that
#' restores the attributes `scikit-learn` renamed; it gives the same labels.
#' `"auto"`, the default, is `"pinned"` everywhere except macOS on Apple
#' Silicon, where the pinned stack cannot be installed at all.  Set the
#' `SWAN_PYTHON_STACK` environment variable to override.
#' @param ... further arguments to pass to [reticulate::py_require()]
#'
#' @returns `NULL`, invisibly; called for the side effect of declaring the
#' requirements.
#' @seealso [swan_python_requirements()] for the requirements themselves.
#' @export
#' @examples
#' py_require_swan()
py_require_swan = function(
    python_version = Sys.getenv("SWAN_PYTHON_VERSION", ""),
    stack = Sys.getenv("SWAN_PYTHON_STACK", "auto"),
    ...) {
  if (isTRUE(reticulate::py_available())) {
    # requirements cannot be declared once Python is running; the interpreter
    # the user already has is the one we will be using
    return(invisible(NULL))
  }
  stack = swan_stack(stack)
  if (!nzchar(python_version)) {
    python_version = if (identical(stack, "pinned")) "3.8" else "3.12"
  }
  if (swan_python_configured()) {
    reticulate::py_require(swan_python_packages(stack), ...)
    return(invisible(NULL))
  }
  reticulate::py_require(
    swan_python_packages(stack),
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
#' @inheritParams py_require_swan
#' @returns A character vector of requirement specifiers.
#' @export
#' @examples
#' swan_python_requirements()
#' swan_python_requirements(stack = "modern")
swan_python_requirements = function(
    stack = Sys.getenv("SWAN_PYTHON_STACK", "auto")) {
  swan_python_packages(swan_stack(stack))
}
