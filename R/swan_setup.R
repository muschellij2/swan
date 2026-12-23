#' Check the `SWaN_accel` `Python` Module
#'
#' `swan` declares its `Python` requirements with [reticulate::py_require()]
#' when the package loads, so the module and its pinned `scikit-learn` 0.23.2
#' stack are resolved on first use and nothing needs to be set up by hand.
#' These functions report on what is actually available, and are what the
#' examples and tests in this package guard themselves with.
#'
#' The first call that touches `Python` resolves the environment, which may
#' download an interpreter and the pinned wheels.  If you would rather supply
#' the interpreter yourself, point `RETICULATE_PYTHON` at it before loading
#' `swan` and install [swan_python_requirements()] into it; `swan` then defers
#' to that interpreter.
#'
#' @returns `have_swan()` returns a single logical value: whether the
#' `SWaN_accel` `Python` module can be imported.
#' @export
#' @rdname swan_setup
#' @seealso [py_require_swan()], [swan_python_requirements()]
#' @examples
#' \donttest{
#'   if (have_swan()) {
#'     swan_version()
#'   }
#' }
have_swan = function() {
  with_swan_tempdir(reticulate::py_module_available("SWaN_accel"))
}

#' @param minimum_version minimum version of the `SWaN_accel` `Python`
#' module to accept.  2.0.0 is the first release with the second-pass fixes.
#' @returns `swan_check()` returns a single logical value: whether the module
#' is available *and* at least `minimum_version`.  It returns `FALSE` rather
#' than erroring when `Python` is unavailable.
#' @export
#' @rdname swan_setup
swan_check = function(minimum_version = "2.0.0") {
  if (!have_swan()) {
    return(FALSE)
  }
  version = try(swan_version(), silent = TRUE)
  if (inherits(version, "try-error") || length(version) == 0 ||
      is.na(version)) {
    return(FALSE)
  }
  ok = try(package_version(version) >= package_version(minimum_version),
           silent = TRUE)
  !inherits(ok, "try-error") && isTRUE(ok)
}

#' @returns `swan_version()` returns the version of the installed
#' `SWaN_accel` module as a single string, or `NA_character_` if it cannot be
#' determined.
#' @export
#' @rdname swan_setup
swan_version = function() {
  with_swan_tempdir({
    # py_list_packages() does not report a distribution installed from a git
    # URL, so read __version__ off the module and fall back to the listing
    version = try(
      as.character(reticulate::import("SWaN_accel")$`__version__`),
      silent = TRUE)
    if (!inherits(version, "try-error") && length(version) == 1 &&
        !is.na(version)) {
      return(version)
    }
    module_version("SWaN_accel")
  })
}

#' @returns `unset_reticulate_python()` returns `NULL`, invisibly; it is
#' called for the side effect of clearing the `RETICULATE_PYTHON` environment
#' variable, which hands environment selection back to
#' [reticulate::py_require()].
#' @export
#' @rdname swan_setup
unset_reticulate_python = function() {
  Sys.unsetenv("RETICULATE_PYTHON")
  invisible(NULL)
}

normalize_module_name = function(x) {
  tolower(gsub("[-_.]+", "-", x))
}

module_version = function(module = "numpy") {
  assertthat::assert_that(assertthat::is.string(module))
  if (!reticulate::py_module_available(module)) {
    stop(paste0(module, " is not installed!"))
  }
  df = reticulate::py_list_packages()
  # pip normalizes distribution names, so SWaN_accel can come back as
  # swan-accel
  version = df$version[normalize_module_name(df$package) ==
                         normalize_module_name(module)]
  if (length(version) == 0) {
    return(NA_character_)
  }
  version[[1]]
}
