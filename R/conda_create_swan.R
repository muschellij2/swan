
#' Create Conda Environmment for `swan`
#'
#' @param envname conda environment name for the modules to be installed
#' @param ... additional arguments to pass to [reticulate::conda_create()]
#'
#' @return Nothing, called for side effects
#' @export
conda_create_swan = function(envname = "swan", ...) {
  reticulate::conda_create(
    envname = envname,
    packages = c("scikit-learn==0.23.2",
                 "pandas==1.1.3",
                 "scipy==1.5.2",
                 "numpy==1.19.2"),
    ...
  )
  reticulate::py_install(
    packages = "git+https://github.com/muschellij2/SWaN_accel",
    pip = TRUE, envname = envname, method = "conda")
  invisible(NULL)
}

#' @rdname conda_create_swan
#' @export
use_swan_condaenv = function(envname = "swan") {
  reticulate::use_condaenv(condaenv = envname, required = TRUE)
}

#' @export
#' @rdname conda_create_swan
unset_reticulate_python = function() {
  Sys.unsetenv("RETICULATE_PYTHON")
}



#' @rdname conda_create_swan
#' @export
have_swan_condaenv = function(envname = "swan") {
  reticulate::condaenv_exists(envname = envname)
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

#' @rdname conda_create_swan
#' @export
swan_version = function() {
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
}

#' @rdname conda_create_swan
#' @export
have_swan = function() {
  reticulate::py_module_available("SWaN_accel")
}

#' @param minimum_version minimum version of the `SWaN_accel` Python
#' module to accept.  2.0.0 is the first release with the second-pass fixes.
#' @rdname conda_create_swan
#' @export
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
