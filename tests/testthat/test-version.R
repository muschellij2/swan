test_that("normalize_module_name() matches pip's distribution-name rules", {
  # pip normalizes to lowercase with runs of -, _ and . collapsed to a single
  # dash, so SWaN_accel is listed as swan-accel
  expect_equal(swan:::normalize_module_name("SWaN_accel"), "swan-accel")
  expect_equal(swan:::normalize_module_name("swan-accel"), "swan-accel")
  expect_equal(swan:::normalize_module_name("scikit_learn"), "scikit-learn")
  expect_equal(swan:::normalize_module_name("a..b__c"), "a-b-c")
  expect_equal(swan:::normalize_module_name(character(0)), character(0))
})

test_that("module_version() rejects anything that is not a single string", {
  expect_error(swan:::module_version(1))
  expect_error(swan:::module_version(c("numpy", "scipy")))
  expect_error(swan:::module_version(NULL))
})

test_that("swan_check() is FALSE rather than an error without the module", {
  # have_swan() wraps its import in tryCatch, so the whole chain has to
  # degrade to FALSE when Python is unavailable; every guarded test and
  # example in the package depends on that
  expect_type(have_swan(), "logical")
  expect_length(have_swan(), 1L)
  expect_type(swan_check(), "logical")
  expect_length(swan_check(), 1L)
  expect_false(is.na(swan_check()))
})

test_that("swan_check() rejects a version below the minimum", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  expect_true(swan_check(minimum_version = "0.0.1"))
  expect_false(swan_check(minimum_version = "99.0.0"))
})

test_that("swan_check() is FALSE for an unparseable minimum_version", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  # package_version() errors on this, and the try() has to swallow it
  expect_false(swan_check(minimum_version = "not a version"))
})

test_that("swan_version() reports the installed module version", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  version = swan_version()
  expect_type(version, "character")
  expect_length(version, 1L)
  expect_false(is.na(version))
  # 2.0.0 is the first release carrying the second-pass fixes
  expect_gte(package_version(version), package_version("2.0.0"))
})

test_that("module_version() reads a version for a declared dependency", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  version = swan:::module_version("numpy")
  expect_type(version, "character")
  expect_length(version, 1L)
  if (identical(swan:::swan_stack(), "pinned")) {
    # the pinned stack names an exact numpy
    expect_equal(version, "1.19.2")
  } else {
    # the modern stack leaves numpy free; only require that it is a real
    # version and newer than the pinned one it replaced
    expect_gt(package_version(version), package_version("1.19.2"))
  }
})

test_that("module_version() returns NA when import and distribution names differ", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  # module_version() checks availability by *import* name but looks the
  # version up by *distribution* name.  Those coincide for numpy but not for
  # scikit-learn, which imports as sklearn and is listed as scikit-learn, so
  # the lookup finds nothing and falls through to NA.  Harmless in practice
  # because the only caller passes "SWaN_accel", but worth pinning down.
  expect_true(reticulate::py_module_available("sklearn"))
  expect_true(is.na(swan:::module_version("sklearn")))
  expect_error(swan:::module_version("scikit-learn"), "is not installed")
})

test_that("module_version() errors for a module that is not installed", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  expect_error(swan:::module_version("notarealmodule_zzz"),
               "is not installed")
})

test_that("swan_base() returns the Python module", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  sw = swan:::swan_base()
  expect_s3_class(sw, "python.builtin.module")
  expect_true(!is.null(sw$swan_first_pass))
  expect_true(!is.null(sw$swan_second_pass))
})

test_that("swan_python_requirements() is the declared pip requirement set", {
  reqs = swan_python_requirements()
  expect_identical(reqs, swan:::swan_python_packages(swan:::swan_stack()))
  # the SWaN_accel requirement is pinned to an exact commit, so a user's
  # results cannot change when the upstream default branch moves
  expect_match(reqs[[1]], "@[0-9a-f]{40}$")
  expect_match(reqs[[1]], "^SWaN_accel @ git\\+https://")
})

test_that("swan_python_configured() sees RETICULATE_PYTHON", {
  conf = swan:::swan_python_configured
  # an interpreter the user chose, so swan defers to it
  expect_true(conf(initialized = FALSE, python = "/some/python"))
  # nothing chosen
  expect_false(conf(initialized = FALSE, python = ""))
  # "managed" is reticulate's own keyword, not a user-chosen interpreter
  expect_false(conf(initialized = FALSE, python = "managed"))
  expect_false(conf(initialized = FALSE, python = "MANAGED"))
  # once Python is running, whatever is running is what we use
  expect_true(conf(initialized = TRUE, python = ""))
})

test_that("swan_python_configured() reads the live environment by default", {
  res = swan:::swan_python_configured()
  expect_type(res, "logical")
  expect_length(res, 1L)
  expect_false(is.na(res))
})

test_that("with_swan_tempdir() redirects TMPDIR and restores it", {
  old = Sys.getenv("TMPDIR", unset = NA)
  inside = swan:::with_swan_tempdir(Sys.getenv("TMPDIR"))
  expect_equal(inside, file.path(tempdir(), "swan-uv"))
  expect_true(dir.exists(file.path(tempdir(), "swan-uv")))
  after = Sys.getenv("TMPDIR", unset = NA)
  expect_equal(after, old)
})

test_that("with_swan_tempdir() restores TMPDIR even when expr errors", {
  old = Sys.getenv("TMPDIR", unset = NA)
  expect_error(swan:::with_swan_tempdir(stop("boom")), "boom")
  expect_equal(Sys.getenv("TMPDIR", unset = NA), old)
})

test_that("unset_reticulate_python() returns NULL invisibly", {
  old = Sys.getenv("RETICULATE_PYTHON", unset = NA)
  on.exit({
    if (!is.na(old)) Sys.setenv(RETICULATE_PYTHON = old)
  }, add = TRUE)
  expect_null(unset_reticulate_python())
  expect_invisible(unset_reticulate_python())
})

test_that("swan_example_data() reads the shipped example", {
  df = swan_example_data()
  expect_s3_class(df, "data.frame")
  expect_named(df, c("HEADER_TIMESTAMP", "X", "Y", "Z"))
  expect_s3_class(df$HEADER_TIMESTAMP, "POSIXct")
  expect_equal(attr(df$HEADER_TIMESTAMP, "tzone"), "UTC")
  # five hours at 80 Hz, 600 complete 30-second windows
  expect_equal(nrow(df), 1440001L)
  expect_false(is.unsorted(df$HEADER_TIMESTAMP))
  # already in g, which is what the model and scaler expect
  expect_lt(sw_median_svm(sw_standardize_data(df)), 3)
})

test_that("swan_base() gives an actionable error when the import fails", {
  # The success path is covered by every other Python test; this is the
  # branch a user without the module actually hits, so the message needs to
  # point at py_require_swan() rather than surfacing a raw reticulate error.
  local_mocked_bindings(
    import = function(...) stop("No module named 'SWaN_accel'"),
    .package = "reticulate"
  )
  expect_error(swan:::swan_base(), "could not be imported")
  expect_error(swan:::swan_base(), "py_require_swan")
  expect_error(swan:::swan_base(), "No module named")
})

test_that("unset_reticulate_python() clears the override", {
  old = Sys.getenv("RETICULATE_PYTHON", unset = NA)
  on.exit({
    if (!is.na(old)) Sys.setenv(RETICULATE_PYTHON = old)
  }, add = TRUE)

  Sys.setenv(RETICULATE_PYTHON = "/not/a/real/python")
  expect_equal(Sys.getenv("RETICULATE_PYTHON"), "/not/a/real/python")
  unset_reticulate_python()
  expect_equal(Sys.getenv("RETICULATE_PYTHON", unset = ""), "")
})
