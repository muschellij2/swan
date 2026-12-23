test_that("the Python requirements name the module and the pinned stack", {
  reqs = swan:::swan_requirement("pinned")
  expect_type(reqs, "character")
  expect_length(reqs, 1L)
  expect_match(reqs, "^SWaN_accel @ git\\+https://")
  # pinned to an exact commit rather than a moving default branch
  expect_match(reqs, "@[0-9a-f]{40}$")

  pkgs = swan:::swan_python_packages("pinned")
  expect_type(pkgs, "character")
  expect_true(reqs %in% pkgs)
  # the pickled model and scaler will not load under a materially newer
  # scikit-learn, so these pins are load-bearing rather than cosmetic
  expect_true(all(c("scikit-learn==0.23.2", "pandas==1.1.3",
                    "scipy==1.5.2", "numpy==1.19.2") %in% pkgs))
})

test_that("py_require_swan() declares requirements and returns NULL invisibly", {
  expect_null(py_require_swan())
  expect_invisible(py_require_swan())
})

test_that("py_require_swan() falls back to 3.8 for an empty python_version", {
  # Sys.getenv() returns "" for an unset variable, which is not a version
  expect_null(py_require_swan(python_version = ""))
})

test_that("py_require_swan() honours SWAN_PYTHON_VERSION", {
  old = Sys.getenv("SWAN_PYTHON_VERSION", unset = NA)
  on.exit({
    if (is.na(old)) {
      Sys.unsetenv("SWAN_PYTHON_VERSION")
    } else {
      Sys.setenv(SWAN_PYTHON_VERSION = old)
    }
  }, add = TRUE)

  # unset now means "let the stack decide": 3.8 for the pinned stack, which
  # has no wheels past 3.8, and 3.12 for the modern one
  Sys.unsetenv("SWAN_PYTHON_VERSION")
  expect_equal(formals(py_require_swan)$python_version |> eval(), "")

  Sys.setenv(SWAN_PYTHON_VERSION = "3.9")
  expect_equal(formals(py_require_swan)$python_version |> eval(), "3.9")
})
