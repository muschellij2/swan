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

test_that("module_version() reads a version for a pinned dependency", {
  skip_if_not(swan_check(), "SWaN_accel is not available")
  expect_equal(swan:::module_version("numpy"), "1.19.2")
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

test_that("have_swan_condaenv() answers for an environment that cannot exist", {
  exists = try(have_swan_condaenv("swan_env_that_does_not_exist_zzz"),
               silent = TRUE)
  skip_if(inherits(exists, "try-error"), "conda is not available")
  expect_false(exists)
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
