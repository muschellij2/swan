#' Standardize Accelerometry Data for `SWaN`
#'
#' Wraps [actibase::acti_standardize_data()] to produce the column names the
#' `SWaN_accel` Python module expects: a `HEADER_TIME_STAMP` time column and
#' three acceleration columns.
#'
#' @param data A `data.frame` with `X`/`Y`/`Z` (any case) and a time column
#' named `time`, `HEADER_TIMESTAMP` or `HEADER_TIME_STAMP`.
#'
#' @return A `data.frame` with exactly four columns, time first.
#' @export
#' @examples
#' df = data.frame(
#'   HEADER_TIMESTAMP = as.POSIXct("2015-01-01", tz = "UTC") + (0:9) / 80,
#'   X = 0, Y = 0, Z = 1)
#' str(sw_standardize_data(df))
sw_standardize_data = function(data) {
  data = actibase::acti_standardize_data(
    data,
    subset_xyz = TRUE,
    colname_time = "HEADER_TIME_STAMP",
    check_xyz = TRUE
  )
  if (!"HEADER_TIME_STAMP" %in% colnames(data)) {
    stop("data must have a time column (time/HEADER_TIMESTAMP/HEADER_TIME_STAMP)")
  }
  if (is.unsorted(data$HEADER_TIME_STAMP)) {
    stop("Time in data must be sorted before running!")
  }
  data = data[, c("HEADER_TIME_STAMP", "X", "Y", "Z")]
  colnames(data) = c("HEADER_TIME_STAMP", swan_axis_names())
  data
}

swan_axis_names = function() {
  paste0(c("X", "Y", "Z"), "_ACCELERATION_METERS_PER_SECOND_SQUARED")
}

#' Median Signal Vector Magnitude
#'
#' @param data A standardized `data.frame`, as from [sw_standardize_data()].
#' @param n Maximum number of rows to use.
#'
#' @return A single number.
#' @export
#' @examples
#' df = data.frame(
#'   HEADER_TIMESTAMP = as.POSIXct("2015-01-01", tz = "UTC") + (0:9) / 80,
#'   X = 0, Y = 0, Z = 1)
#' sw_median_svm(sw_standardize_data(df))
sw_median_svm = function(data, n = 1e5L) {
  xyz = as.matrix(data[seq_len(min(nrow(data), n)), swan_axis_names(),
                       drop = FALSE])
  svm = sqrt(rowSums(xyz^2))
  stats::median(svm[is.finite(svm)])
}

#' Check and Convert Acceleration Units to Gravity
#'
#' `SWaN`'s model and scaler were fit on data in units of gravity: the scaler's
#' mean for `SMV_ENERGY_SUM` is 30.17, which is 30 one-second sub-windows times
#' `(1 g)^2`.  Despite the `METERS_PER_SECOND_SQUARED` column names the Python
#' module uses, passing \eqn{m/s^2} scales every energy feature by
#' \eqn{9.80665^2 \approx 96} and every spectral power feature by 9.80665,
#' which changes the predictions without raising an error.
#'
#' @param data A standardized `data.frame`, as from [sw_standardize_data()].
#' @param units One of `"auto"` (detect from the median signal vector
#' magnitude), `"g"` or `"m/s2"`.
#' @param verbose Print the detected units.
#'
#' @return `data`, with the acceleration columns in gravity (g).
#' @export
#' @examples
#' df = data.frame(
#'   HEADER_TIMESTAMP = as.POSIXct("2015-01-01", tz = "UTC") + (0:9) / 80,
#'   X = 0, Y = 0, Z = 9.80665)
#' out = sw_check_units(sw_standardize_data(df))
#' sw_median_svm(out)
sw_check_units = function(data, units = c("auto", "g", "m/s2"),
                          verbose = TRUE) {
  units = match.arg(units)
  svm = sw_median_svm(data)
  detected = if (is.finite(svm) && svm > 3) "m/s2" else "g"

  if (units == "auto") {
    units = detected
    if (verbose) {
      message(sprintf("Detected acceleration units: %s (median SVM = %.3f)",
                      units, svm))
    }
  } else if (units != detected) {
    warning(sprintf(
      paste0("units was given as '%s' but the median signal vector magnitude ",
             "is %.3f, which looks like '%s'. SWaN's model expects g."),
      units, svm, detected))
  }

  if (units == "m/s2") {
    data[, swan_axis_names()] = data[, swan_axis_names()] / 9.80665
  }
  data
}
