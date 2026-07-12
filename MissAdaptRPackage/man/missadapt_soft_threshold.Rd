\name{missadapt_soft_threshold}
\alias{missadapt_soft_threshold}
\alias{print.missadapt_soft_threshold}
\alias{summary.missadapt_soft_threshold}
\alias{plot.missadapt_soft_threshold}
\title{Run the MissAdapt Shiny soft-threshold calculation as an R function}
\usage{
missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = sigmaR^2,
  B_FLCI = 1,
  digits = NULL,
  return_plot_data = TRUE
)

\method{print}{missadapt_soft_threshold}(x, ...)

\method{summary}{missadapt_soft_threshold}(object, ...)

\method{plot}{missadapt_soft_threshold}(x, ...)
}
\arguments{
\item{YU}{Unrestricted estimate.}
\item{sigmaU}{Standard error of \code{YU}.}
\item{YR}{Restricted estimate.}
\item{sigmaR}{Standard error of \code{YR}.}
\item{VUR}{Covariance between \code{YU} and \code{YR}. The default
\code{sigmaR^2} matches the Shiny app default.}
\item{B_FLCI}{Integer from 0 to 9 used as the FLCI bias bound.}
\item{digits}{Display digits. If \code{NULL}, use the Shiny app rule based on
the decimal places in \code{YU}.}
\item{return_plot_data}{Whether to return risk curve data.}
\item{x, object}{A \code{missadapt_soft_threshold} object.}
\item{...}{Additional arguments passed to methods.}
}
\value{
An object of class \code{missadapt_soft_threshold}. Important components
include \code{inputs}, \code{variance_components}, \code{diagnostics},
\code{estimates}, \code{risk}, \code{flci}, \code{coverage},
\code{summary_table}, \code{explanation}, and \code{risk_curve_data}.
}
\description{
This is the main user-facing wrapper. It follows the Shiny server calculation
blocks in order and returns the results that the web app displayed.
}
\examples{
\donttest{
result <- missadapt_soft_threshold()
result$summary_table
result$explanation
head(result$risk_curve_data)
}
}
