swan_base = function() {
  sw = with_swan_tempdir(try(reticulate::import("SWaN_accel"), silent = TRUE))
  if (inherits(sw, "try-error")) {
    stop(paste0(
      "The 'SWaN_accel' Python module could not be imported.\n",
      "By default it is declared with py_require_swan() and installed on ",
      "first use; see ?py_require_swan and ?swan_setup.\n",
      "Original error:\n", as.character(sw)), call. = FALSE)
  }
  sw
}
