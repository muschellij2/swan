test_that("the pinned stack is ruled out only on Apple Silicon macOS", {
  f = swan:::swan_pinned_stack_unavailable
  expect_true(f("Darwin", "arm64"))
  expect_true(f("Darwin", "arm64e"))
  expect_false(f("Darwin", "x86_64"))
  expect_false(f("Linux", "aarch64"))
  expect_false(f("Linux", "x86_64"))
  expect_false(f("Windows", "x86-64"))
})

test_that("swan_stack() resolves auto, explicit choices and the env var", {
  expect_equal(swan:::swan_stack("pinned"), "pinned")
  expect_equal(swan:::swan_stack("modern"), "modern")
  # an unset environment variable reads as "", which must fall back to auto
  expect_true(swan:::swan_stack("") %in% c("pinned", "modern"))
  expect_true(swan:::swan_stack("auto") %in% c("pinned", "modern"))
  expect_error(swan:::swan_stack("nonsense"))

  old = Sys.getenv("SWAN_PYTHON_STACK", unset = NA)
  on.exit({
    if (is.na(old)) Sys.unsetenv("SWAN_PYTHON_STACK") else
      Sys.setenv(SWAN_PYTHON_STACK = old)
  }, add = TRUE)
  Sys.setenv(SWAN_PYTHON_STACK = "modern")
  expect_equal(swan_python_requirements(), swan_python_requirements("modern"))
})

test_that("each stack declares the right pins", {
  pinned = swan_python_requirements("pinned")
  modern = swan_python_requirements("modern")

  # the pinned stack is the one the model was fit with, exactly
  expect_true(all(c("scikit-learn==0.23.2", "pandas==1.1.3",
                    "scipy==1.5.2", "numpy==1.19.2") %in% pinned))

  # the modern stack leaves numpy, scipy and pandas free, but must keep
  # scikit-learn below 1.10: from there the calibrators are fed
  # predict_proba-derived logits rather than the decision_function scores
  # they were fitted on, which changes predictions without erroring
  expect_true("scikit-learn>=1.0,<1.10" %in% modern)
  expect_false(any(grepl("==", modern[-1])))

  # both pin SWaN_accel to an exact commit, and to different ones
  expect_match(pinned[[1]], "@[0-9a-f]{40}$")
  expect_match(modern[[1]], "@[0-9a-f]{40}$")
  expect_false(identical(swan:::swan_commit("pinned"),
                         swan:::swan_commit("modern")))
})

# py_require_swan(stack = ...) deliberately has no test here.  Calling it
# *adds* to reticulate's global requirement set, so declaring both stacks in
# one session asks for scikit-learn==0.23.2 and scikit-learn>=1.0,<1.10 at
# once, which cannot be satisfied and makes every later Python test in the
# session skip.  The stack is chosen before the package loads, not during a
# session; swan_stack() and swan_python_packages() above cover the decision.
