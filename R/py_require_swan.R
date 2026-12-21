swan_requirement = function() {
  "SWaN_accel @ git+https://github.com/muschellij2/SWaN_accel"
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

#' Command for `py_require` for `SWaN_accel`
#'
#' Declares the Python requirements for `SWaN_accel`.  The module is installed
#' from GitHub, together with the `scikit-learn` 0.23.2 stack the shipped
#' model and scaler were fit with.  Called from `.onLoad()`, so in most cases
#' you do not need to call it yourself.
#'
#' @param python_version the Python version to use.  Defaults to the
#' `SWAN_PYTHON_VERSION` environment variable, or `"3.8"` if it is not set.
#' The pinned `scikit-learn`, `pandas`, `scipy` and `numpy` releases have no
#' wheels for Python 3.9 or later.
#' @param ... further arguments to pass to [reticulate::py_require()]
#'
#' @returns `NULL`, invisibly; called for the side effect of declaring the
#' requirements.
#' @export
#' @examples
#' py_require_swan()
py_require_swan = function(
    python_version = Sys.getenv("SWAN_PYTHON_VERSION", "3.8"),
    ...) {
  if (!nzchar(python_version)) {
    python_version = "3.8"
  }
  reticulate::py_require(
    swan_python_packages(),
    python_version = python_version,
    ...)
  invisible(NULL)
}
