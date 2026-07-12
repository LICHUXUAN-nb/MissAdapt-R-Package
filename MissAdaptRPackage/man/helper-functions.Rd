\name{check_missadapt_inputs}
\alias{check_missadapt_inputs}
\alias{compute_variance_components}
\alias{compute_bias_diagnostics}
\alias{lookup_soft_threshold}
\alias{soft_threshold_delta}
\alias{compute_gmm_estimator}
\alias{compute_soft_threshold_estimate}
\alias{compute_soft_threshold_risk_Eb}
\alias{compute_risk_functions}
\alias{lookup_nonlinear_regret}
\alias{lookup_flci_critical_value}
\alias{compute_flci_rejection_probabilities}
\alias{compute_flci_coverage}
\alias{make_summary_table}
\alias{make_explanation_text}
\alias{make_risk_curve_data}
\title{Step-by-step helper functions mirroring the Shiny server}
\usage{
check_missadapt_inputs(
  YU,
  sigmaU,
  YR,
  sigmaR,
  VUR,
  B_FLCI = 1,
  digits = NULL,
  return_plot_data = TRUE
)

compute_variance_components(sigmaU, sigmaR, VUR)

compute_bias_diagnostics(YU, YR, sigmaU, sigmaR, variance, digits = NULL)

lookup_soft_threshold(corr)

soft_threshold_delta(tO, st)

compute_gmm_estimator(YU, YO, variance)

compute_soft_threshold_estimate(YU, YO, variance, st, GMM, digits = NULL)

compute_soft_threshold_risk_Eb(l, b_grid = NULL)

compute_risk_functions(corr, st)

lookup_nonlinear_regret(corr)

lookup_flci_critical_value(corr, B_FLCI = 1)

compute_flci_rejection_probabilities(corr, st, c_value, b_grid = NULL)

compute_flci_coverage(rejection)

make_summary_table(inputs, variance, estimates, risk, flci, coverage)

make_explanation_text(
  inputs,
  variance,
  diagnostics,
  estimates,
  risk,
  nonlinear_regret,
  flci
)

make_risk_curve_data(risk)
}
\arguments{
\item{YU, YR}{Unrestricted and restricted estimates.}
\item{sigmaU, sigmaR}{Standard errors of \code{YU} and \code{YR}.}
\item{VUR}{Covariance between \code{YU} and \code{YR}.}
\item{B_FLCI}{Integer FLCI bias bound from 0 to 9.}
\item{digits}{Display digits.}
\item{return_plot_data}{Whether plot data should be returned by the main wrapper.}
\item{variance}{Output from \code{compute_variance_components()}.}
\item{corr}{Correlation between \code{YU} and \code{YR - YU}.}
\item{tO}{Over-identification statistic.}
\item{st}{Soft-threshold cutoff.}
\item{YO}{Difference \code{YR - YU}.}
\item{GMM}{Efficient GMM estimate.}
\item{l}{Soft-threshold cutoff used inside the risk formula.}
\item{b_grid}{Bias grid; defaults to the grid from \code{shiny/grid.R}.}
\item{c_value}{FLCI critical value.}
\item{rejection}{FLCI rejection probabilities.}
\item{inputs, estimates, risk, flci, coverage, diagnostics, nonlinear_regret}{Intermediate lists returned by earlier helpers.}
}
\value{
Each helper returns the corresponding intermediate object used by
\code{missadapt_soft_threshold()}.
}
\description{
These helpers split the Shiny server into auditable calculation blocks. They
are exported so a beginner user can run and inspect each step numerically.
}
