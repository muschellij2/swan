#' Run SWaN First Pass Prediction of Non-wear
#'
#' @inheritParams swan
#' @export
#' @return A `data.frame` of window-level predictions, without names changed
#' from the Python output, or `NULL` if no complete window could be scored.
#' @examples
#' if (swan_check()) {
#'   file = system.file("extdata", "73557_subset.csv.gz", package = "swan")
#'   df = read.csv(file)
#'   df$HEADER_TIMESTAMP = as.POSIXct(sub("Z$", "", df$HEADER_TIMESTAMP),
#'                                    format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
#'   first = sw_first_pass(df, sample_rate = 80L)
#'   table(first$PREDICTED)
#' }
sw_first_pass = function(df, sample_rate = NULL, units = c("auto", "g", "m/s2"),
                         resample = TRUE, verbose = TRUE) {
  units = match.arg(units)
  sw = swan_base()
  df = sw_standardize_data(df)
  sample_rate = actibase::get_sample_rate(df, sample_rate = sample_rate)
  assertthat::assert_that(
    is.numeric(sample_rate), length(sample_rate) == 1L,
    is.finite(sample_rate), sample_rate > 0
  )
  df = sw_check_units(df, units = units, verbose = verbose)
  tzone = attr(df$HEADER_TIME_STAMP, "tzone")

  out = sw$swan_first_pass$estimate_nonwear(
    df = df,
    sampling_rate = sample_rate,
    # units were already resolved and converted above; tell Python so its own
    # detection cannot disagree silently
    units = "g",
    resample = resample,
    verbose = verbose
  )
  if (!is.null(out)) {
    out = sw_set_tz(out, tzone)
  }
  out
}

#' Run SWaN Correction/Smoothing of Predictions
#'
#' @inheritParams swan
#' @export
#' @return A `data.frame` of corrected predictions, without names changed
#' from the Python output, or `NULL` if `df` held no usable predictions.
#' @examples
#' if (swan_check()) {
#'   file = system.file("extdata", "73557_subset.csv.gz", package = "swan")
#'   df = read.csv(file)
#'   df$HEADER_TIMESTAMP = as.POSIXct(sub("Z$", "", df$HEADER_TIMESTAMP),
#'                                    format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
#'   second = sw_second_pass(sw_first_pass(df, sample_rate = 80L))
#'   table(second$PREDICTION)
#' }
sw_second_pass = function(df, last_bout_nonwear = TRUE) {
  assertthat::assert_that(
    is.data.frame(df),
    assertthat::is.flag(last_bout_nonwear)
  )
  sw = swan_base()
  tzone = attr(df$HEADER_TIME_STAMP, "tzone")
  out = sw$swan_second_pass$correct_nonwear_predictions(
    df = df, last_bout_nonwear = last_bout_nonwear)
  if (is.null(out) || !is.data.frame(out) || nrow(out) == 0) {
    return(NULL)
  }
  sw_set_tz(out, tzone)
}

sw_set_tz = function(out, tzone) {
  if (is.null(tzone) || !nzchar(tzone)) {
    return(out)
  }
  for (col in c("HEADER_TIME_STAMP", "START_TIME", "STOP_TIME")) {
    if (col %in% colnames(out)) {
      attr(out[[col]], "tzone") = tzone
    }
  }
  out
}


#' Run SWaN
#'
#' Estimates sleep-wear, wake-wear and non-wear in 30-second windows of
#' wrist-worn accelerometry.
#'
#' @param df A `data.frame` with `X`/`Y`/`Z` and a time in
#' `time`/`HEADER_TIMESTAMP`/`HEADER_TIME_STAMP`.
#' @param sample_rate The sampling rate of `df`, in Hz.  If `NULL`, it is
#' estimated from the timestamps with [actibase::get_sample_rate()].
#' @param units One of `"auto"` (detect from the median signal vector
#' magnitude), `"g"` or `"m/s2"`.  `SWaN`'s model expects gravity; see
#' [sw_check_units()].
#' @param resample Resample to 80 Hz when `sample_rate` differs.  The model and
#' scaler were fit at 80 Hz and the spectral features are not scale-free in the
#' sampling rate, so this defaults to `TRUE`.  It is a no-op at 80 Hz.
#' @param last_bout_nonwear Force the final bout to non-wear, which is what the
#' Python module's day-wise pipeline does because that bout comes from the next
#' day's context and is trimmed off.  See Details.
#' @param verbose Print progress and the detected units.
#'
#' @details
#' `last_bout_nonwear` is kept `TRUE` by default so results match the upstream
#' module, but it is worth understanding.  When a whole recording is scored in
#' one call there is no trailing context, so the final bout is real data and
#' forcing it to non-wear can be wrong.  On the example shipped with this
#' package it moves 121 of 600 windows between sleep and non-wear.
#'
#' The second pass is a whole-recording smoother: its rules measure distance to
#' the nearest long sleep and non-wear bouts, so scoring a recording in pieces
#' does not give the same answer as scoring it whole.  Score whole recordings.
#'
#' @return A list with `first_pass` and `second_pass` `tibble`s.
#' @export
#' @examples
#' if (swan_check()) {
#'   file = system.file("extdata", "73557_subset.csv.gz", package = "swan")
#'   if (requireNamespace("readr", quietly = TRUE)) {
#'     df = readr::read_csv(file, show_col_types = FALSE)
#'     readr::stop_for_problems(df)
#'   } else {
#'     df = read.csv(file)
#'     df$HEADER_TIMESTAMP = as.POSIXct(sub("Z$", "", df$HEADER_TIMESTAMP),
#'                                      format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
#'   }
#'   out = swan(df, sample_rate = 80L)
#'   out$second_pass %>% dplyr::count(prediction)
#' }
swan = function(df, sample_rate = NULL, units = c("auto", "g", "m/s2"),
                resample = TRUE, last_bout_nonwear = TRUE, verbose = TRUE) {
  header_time_stamp = predicted = prediction = NULL
  rm(list = c("header_time_stamp", "predicted", "prediction"))
  units = match.arg(units)
  assertthat::assert_that(
    is.data.frame(df),
    assertthat::is.flag(resample),
    assertthat::is.flag(last_bout_nonwear),
    assertthat::is.flag(verbose)
  )
  nonwear = sw_first_pass(df = df, sample_rate = sample_rate, units = units,
                          resample = resample, verbose = verbose)
  if (is.null(nonwear) || nrow(nonwear) == 0) {
    stop("First pass did not detect any data/features, cannot get non-wear")
  }
  corrected = sw_second_pass(df = nonwear,
                             last_bout_nonwear = last_bout_nonwear)
  if (is.null(corrected)) {
    stop("Second pass returned no corrected predictions")
  }
  nonwear = janitor::clean_names(nonwear)
  nonwear = dplyr::as_tibble(nonwear)
  nonwear = nonwear %>%
    dplyr::select(header_time_stamp, predicted, dplyr::everything())
  corrected = janitor::clean_names(corrected)
  corrected = dplyr::as_tibble(corrected)
  corrected = corrected %>%
    dplyr::select(header_time_stamp, prediction, predicted,
                  dplyr::everything())
  list(
    first_pass = nonwear,
    second_pass = corrected
  )
}
