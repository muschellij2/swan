#' Example Raw Accelerometer Data
#'
#' Five hours of raw, sub-second wrist accelerometry shipped with the package,
#' for use in examples, tests and the vignette.
#'
#' The data are 1,440,001 samples at 80 Hz (five hours, 600 complete 30-second
#' windows) from participant 73557 of the 2013-2014 National Health and
#' Nutrition Examination Survey (NHANES) 80 Hz accelerometry release.
#' Acceleration is in units of gravity (g), which is what `SWaN`'s model and
#' scaler expect; see [sw_check_units()].
#'
#' @source National Health and Nutrition Examination Survey 2013-2014,
#' <https://wwwn.cdc.gov/nchs/nhanes/>.
#'
#' @returns A `data.frame` with 1,440,001 rows and four columns:
#' \describe{
#'   \item{HEADER_TIMESTAMP}{`POSIXct`, in UTC.}
#'   \item{X, Y, Z}{`numeric` acceleration along each axis, in gravity (g).}
#' }
#' @export
#' @examples
#' df = swan_example_data()
#' str(df)
#' nrow(df) / 80 / 60 / 60  # hours
swan_example_data = function() {
  file = system.file("extdata", "73557_subset.rds", package = "swan")
  if (!nzchar(file)) {
    stop("The example data could not be found in the installed package.")
  }
  readRDS(file)
}
