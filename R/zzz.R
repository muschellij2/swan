.onLoad <- function(libname, pkgname) {
  # declaration only: nothing is downloaded until Python is first used, and
  # an already-configured interpreter is left alone
  try(py_require_swan(), silent = TRUE)
}

.onUnload <- function(libpath) {
  dir = file.path(tempdir(), "swan-uv")
  if (dir.exists(dir)) {
    unlink(dir, recursive = TRUE, force = TRUE)
  }
}
