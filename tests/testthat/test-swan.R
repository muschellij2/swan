testthat::test_that("sw_standardize_data gives SWaN column names", {
  df = data.frame(
    HEADER_TIMESTAMP = as.POSIXct("2015-01-01", tz = "UTC") + (0:9) / 80,
    X = 0, Y = 0, Z = 1)
  out = sw_standardize_data(df)
  testthat::expect_named(out, c("HEADER_TIME_STAMP", swan_axis_names()))

  # lower case and a `time` column work too
  df2 = stats::setNames(df, c("time", "x", "y", "z"))
  testthat::expect_equal(sw_standardize_data(df2), out)

  # extra columns are dropped, not passed on as a fourth axis
  df3 = df
  df3$FLAG = 1L
  testthat::expect_equal(sw_standardize_data(df3), out)

  # unsorted time is an error
  df4 = df[c(2, 1, 3:10), ]
  testthat::expect_error(sw_standardize_data(df4), "sorted")
})

testthat::test_that("units are detected and converted to g", {
  df = data.frame(
    HEADER_TIMESTAMP = as.POSIXct("2015-01-01", tz = "UTC") + (0:9) / 80,
    X = 0, Y = 0, Z = 1)
  g = sw_standardize_data(df)
  testthat::expect_equal(sw_median_svm(g), 1)

  ms2 = g
  ms2[, swan_axis_names()] = ms2[, swan_axis_names()] * 9.80665
  testthat::expect_equal(sw_median_svm(ms2), 9.80665)

  testthat::expect_message(out <- sw_check_units(ms2), "m/s2")
  testthat::expect_equal(sw_median_svm(out), 1)

  # g data stays put
  testthat::expect_equal(
    sw_median_svm(suppressMessages(sw_check_units(g))), 1)

  # declaring the wrong units warns
  testthat::expect_warning(sw_check_units(ms2, units = "g"), "looks like")
  testthat::expect_warning(sw_check_units(g, units = "m/s2"), "looks like")
})

testthat::test_that("swan gives 3 classes", {
  testthat::skip_if_not_installed("readr")
  testthat::skip_if_not(swan_check(), "SWaN_accel is not available")
  file = system.file("extdata", "73557_subset.csv.gz", package = "swan")

  df = readr::read_csv(file, show_col_types = FALSE)
  readr::stop_for_problems(df)
  out = swan(df, sample_rate = 80L)
  testthat::expect_named(out, c("first_pass", "second_pass"))
  testthat::expect_true(
    all(out$second_pass$prediction %in% c("Nonwear", "Sleep", "Wear"))
  )

  tab = out$second_pass %>% dplyr::count(prediction)
  att = attributes(tab)
  att$pandas.index = NULL
  attributes(tab) = att

  check_tab = structure(
    list(prediction = c("Nonwear", "Sleep", "Wear"),
         n = c(121L, 126L, 353L)),
    row.names = c(NA, 3L),
    class = c("tbl_df", "tbl", "data.frame"))
  testthat::expect_equal(tab, check_tab)

  # the smoothed probabilities are the first-pass probabilities, carried
  # through, not a permutation of them
  testthat::expect_equal(out$second_pass$prob_wear_smooth,
                         out$second_pass$prob_wear)
  testthat::expect_equal(out$second_pass$prob_sleep_smooth,
                         out$second_pass$prob_sleep)
  testthat::expect_equal(out$second_pass$prob_nwear_smooth,
                         out$second_pass$prob_nwear)
})

testthat::test_that("sample_rate is estimated when not supplied", {
  testthat::skip_if_not_installed("readr")
  testthat::skip_if_not(swan_check(), "SWaN_accel is not available")
  file = system.file("extdata", "73557_subset.csv.gz", package = "swan")
  df = readr::read_csv(file, show_col_types = FALSE)
  guessed = swan(df)
  given = swan(df, sample_rate = 80L)
  testthat::expect_equal(guessed$second_pass$prediction,
                         given$second_pass$prediction)
})

testthat::test_that("m/s^2 input gives the same answer as g input", {
  testthat::skip_if_not_installed("readr")
  testthat::skip_if_not(swan_check(), "SWaN_accel is not available")
  file = system.file("extdata", "73557_subset.csv.gz", package = "swan")
  df = readr::read_csv(file, show_col_types = FALSE)
  ms2 = df
  ms2[, c("X", "Y", "Z")] = ms2[, c("X", "Y", "Z")] * 9.80665
  testthat::expect_equal(
    swan(ms2)$second_pass$prediction,
    swan(df)$second_pass$prediction)
})
