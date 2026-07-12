# The functions in this file follow shiny/app.R one calculation block at a
# time. The lookup tables are loaded from inst/extdata/shiny-grid.R, an exact
# copy of shiny/grid.R from the GitHub Shiny app source snapshot.

missadapt_lookup_tables <- local({
  cache <- NULL

  function() {
    if (is.null(cache)) {
      grid_path <- system.file(
        "extdata",
        "shiny-grid.R",
        package = "MissAdapt",
        mustWork = TRUE
      )
      env <- new.env(parent = parent.env(environment()))
      sys.source(grid_path, envir = env, keep.source = FALSE)

      cache <<- list(
        st_thresholds_grid = env$st_thresholds_grid,
        b_grid = env$b_grid,
        rho_tbl = env$rho_tbl,
        rho_b_over_sigma = env$rho_b_over_sigma,
        flci_adaptive_st_cv_grid = env$flci_adaptive_st_cv_grid,
        adaptive_nonlinear_regret_grid = env$adaptive_nonlinear_regret_grid,
        sigma_uo_abs_grid = abs(tanh(seq(-3, -0.05, 0.05))),
        sigma_uo_signed_grid = tanh(seq(-3, -0.05, 0.05))
      )
    }

    cache
  }
})

is_scalar_number <- function(x) {
  is.numeric(x) && length(x) == 1L && is.finite(x)
}

infer_shiny_digits <- function(YU) {
  hits <- which(round(YU, 1:20) == YU)
  if (length(hits) > 0L) {
    hits[[1L]]
  } else {
    6L
  }
}

format_interval <- function(lower, upper, digits) {
  paste0("[", round(lower, digits), ",", round(upper, digits), "]")
}

format_percent_shiny <- function(x) {
  paste0(format(100 * round(x, 2), trim = TRUE, scientific = FALSE), "%")
}

format_percent_from_rounded <- function(x) {
  paste0(format(100 * x, trim = TRUE, scientific = FALSE), "%")
}

#' Check MissAdapt soft-threshold inputs
#'
#' Mirrors the Shiny app input block in `shiny/app.R` lines 129-134 and the
#' FLCI slider read in line 184.
#'
#' @param YU Unrestricted estimate.
#' @param sigmaU Standard error of `YU`.
#' @param YR Restricted estimate.
#' @param sigmaR Standard error of `YR`.
#' @param VUR Covariance between `YU` and `YR`. Defaults in the main function
#'   to `sigmaR^2`, matching the Shiny app default.
#' @param B_FLCI Bias bound for the fixed-length confidence interval. The
#'   Shiny grid supports integer values from 0 to 9.
#' @param digits Number of displayed decimal places. If `NULL`, the Shiny
#'   app's rule based on the decimal places in `YU` is used.
#' @param return_plot_data Whether the main function should return risk plot
#'   data.
#'
#' @return A list of checked inputs.
#' @export
check_missadapt_inputs <- function(YU,
                                   sigmaU,
                                   YR,
                                   sigmaR,
                                   VUR,
                                   B_FLCI = 1,
                                   digits = NULL,
                                   return_plot_data = TRUE) {
  names_to_check <- c("YU", "sigmaU", "YR", "sigmaR", "VUR", "B_FLCI")
  values <- list(YU = YU, sigmaU = sigmaU, YR = YR, sigmaR = sigmaR,
                 VUR = VUR, B_FLCI = B_FLCI)

  bad <- names_to_check[!vapply(values[names_to_check], is_scalar_number, logical(1))]
  if (length(bad) > 0L) {
    stop("These inputs must be finite numeric scalars: ",
         paste(bad, collapse = ", "), call. = FALSE)
  }

  if (sigmaU <= 0 || sigmaR <= 0) {
    stop("sigmaU and sigmaR must both be positive.", call. = FALSE)
  }

  if (B_FLCI < 0 || B_FLCI > 9 || abs(B_FLCI - round(B_FLCI)) > .Machine$double.eps^0.5) {
    stop("B_FLCI must be an integer from 0 to 9, matching shiny/grid.R.",
         call. = FALSE)
  }

  if (!is.null(digits)) {
    if (!is_scalar_number(digits) || digits < 0 || digits > 20 ||
        abs(digits - round(digits)) > .Machine$double.eps^0.5) {
      stop("digits must be NULL or an integer from 0 to 20.", call. = FALSE)
    }
    digits <- as.integer(round(digits))
  } else {
    digits <- infer_shiny_digits(YU)
  }

  if (!is.logical(return_plot_data) || length(return_plot_data) != 1L ||
      is.na(return_plot_data)) {
    stop("return_plot_data must be TRUE or FALSE.", call. = FALSE)
  }

  list(
    YU = YU,
    sigmaU = sigmaU,
    YR = YR,
    sigmaR = sigmaR,
    VUR = VUR,
    B_FLCI = as.integer(round(B_FLCI)),
    digits = digits,
    return_plot_data = return_plot_data
  )
}

#' Compute Shiny variance components
#'
#' Mirrors `shiny/app.R` lines 135-139.
#'
#' @param sigmaU Standard error of `YU`.
#' @param sigmaR Standard error of `YR`.
#' @param VUR Covariance between `YU` and `YR`.
#'
#' @return A list with `VU`, `VR`, `VO`, `sigmaO`, `VUO`, and `corr`.
#' @export
compute_variance_components <- function(sigmaU, sigmaR, VUR) {
  VU <- sigmaU^2
  VR <- sigmaR^2
  VO <- VR - 2 * VUR + VU

  if (!is.finite(VO) || VO <= 0) {
    stop("VO = sigmaR^2 - 2 * VUR + sigmaU^2 must be positive.",
         call. = FALSE)
  }

  VUO <- VUR - VU
  sigmaO <- sqrt(VO)
  corr <- VUO / sigmaO / sqrt(VU)

  if (!is.finite(corr) || abs(corr) >= 1) {
    stop("The implied correlation between YU and (YR - YU) must be finite and have absolute value below 1.",
         call. = FALSE)
  }

  list(
    VU = VU,
    VR = VR,
    VO = VO,
    sigmaO = sigmaO,
    VUO = VUO,
    corr = corr,
    relative_efficiency = 1 - corr^2
  )
}

#' Compute bias and precision diagnostics
#'
#' Mirrors the diagnostic text block in `shiny/app.R` lines 93-125 and uses the
#' same `YO` and `tO` definitions as lines 146-147.
#'
#' @param YU Unrestricted estimate.
#' @param YR Restricted estimate.
#' @param sigmaU Standard error of `YU`.
#' @param sigmaR Standard error of `YR`.
#' @param variance Components returned by [compute_variance_components()].
#' @param digits Display digits.
#'
#' @return A diagnostic list.
#' @export
compute_bias_diagnostics <- function(YU, YR, sigmaU, sigmaR, variance, digits = NULL) {
  if (is.null(digits)) {
    digits <- infer_shiny_digits(YU)
  }

  lookup <- missadapt_lookup_tables()
  YO <- YR - YU
  tO <- YO / variance$sigmaO
  warnings <- character()

  if (sigmaR >= sigmaU) {
    warnings <- c(
      warnings,
      "YU is no less precise than YR and already optimal. There is no need to adapt."
    )
  }
  if (abs(variance$corr) > max(lookup$sigma_uo_abs_grid)) {
    warnings <- c(
      warnings,
      "YR is very precise relative to YU and adaptation incurs large regret. Proceed with caution."
    )
  }
  if (abs(variance$corr) < min(lookup$sigma_uo_abs_grid)) {
    warnings <- c(
      warnings,
      "YU is not much less precise than YR. Adaptation will have little effect."
    )
  }

  list(
    YO = YO,
    bias_estimate = YO,
    bias_estimate_display = round(YO, 2),
    sigmaO = variance$sigmaO,
    sigmaO_display = round(variance$sigmaO, 2),
    tO = tO,
    tO_display = round(tO, digits),
    corr = variance$corr,
    corr_display = round(variance$corr, 2),
    relative_efficiency = variance$relative_efficiency,
    relative_efficiency_display = round(variance$relative_efficiency, 2),
    warnings = warnings
  )
}

#' Look up the adaptive soft-threshold value
#'
#' Mirrors `shiny/app.R` lines 141-144 using `st_thresholds_grid` from
#' `shiny/grid.R` lines 1-13.
#'
#' @param corr Correlation between `YU` and `YR - YU`.
#'
#' @return A list with the interpolation grid and the threshold `st`.
#' @export
lookup_soft_threshold <- function(corr) {
  lookup <- missadapt_lookup_tables()
  st_function <- stats::splinefun(
    lookup$sigma_uo_abs_grid,
    lookup$st_thresholds_grid,
    method = "fmm",
    ties = mean
  )
  st <- st_function(abs(corr))

  list(
    st = as.numeric(st),
    corr_abs = abs(corr),
    sigma_uo_grid = lookup$sigma_uo_abs_grid,
    st_thresholds_grid = lookup$st_thresholds_grid
  )
}

#' Soft-threshold the over-identification statistic
#'
#' Mirrors the inner expression in `shiny/app.R` line 149.
#'
#' @param tO Over-identification statistic `(YR - YU) / std(YR - YU)`.
#' @param st Soft-threshold cutoff.
#'
#' @return The soft-thresholded scaled bias adjustment.
#' @export
soft_threshold_delta <- function(tO, st) {
  (tO > st) * (tO - st) + (tO < -st) * (tO + st)
}

#' Compute the efficient GMM estimator under the restriction
#'
#' Mirrors `shiny/app.R` line 148.
#'
#' @param YU Unrestricted estimate.
#' @param YO Difference `YR - YU`.
#' @param variance Components returned by [compute_variance_components()].
#'
#' @return A list with `GMM`, `V_GMM`, and `se_GMM`.
#' @export
compute_gmm_estimator <- function(YU, YO, variance) {
  GMM <- YU - variance$VUO / variance$VO * YO
  V_GMM <- variance$VU - variance$VUO / variance$VO * variance$VUO

  if (!is.finite(V_GMM) || V_GMM < 0) {
    stop("The computed GMM variance is not valid.", call. = FALSE)
  }

  list(
    GMM = GMM,
    V_GMM = V_GMM,
    se_GMM = sqrt(V_GMM)
  )
}

#' Compute the adaptive soft-threshold estimate
#'
#' Mirrors `shiny/app.R` lines 146-153.
#'
#' @param YU Unrestricted estimate, used only to infer Shiny display digits if
#'   `digits` is `NULL`.
#' @param YO Difference `YR - YU`.
#' @param variance Components returned by [compute_variance_components()].
#' @param st Soft-threshold cutoff.
#' @param GMM Efficient estimate returned by [compute_gmm_estimator()].
#' @param digits Display digits.
#'
#' @return A list with raw and displayed versions of `tO`, `GMM`, and
#'   `adaptive_st`.
#' @export
compute_soft_threshold_estimate <- function(YU, YO, variance, st, GMM, digits = NULL) {
  if (is.null(digits)) {
    digits <- infer_shiny_digits(YU)
  }

  tO <- YO / variance$sigmaO
  delta <- soft_threshold_delta(tO, st)
  adaptive_st <- variance$VUO / variance$sigmaO * delta + GMM

  list(
    st = st,
    delta = delta,
    tO = tO,
    tO_display = round(tO, digits),
    GMM = GMM,
    GMM_display = round(GMM, digits),
    adaptive_st = adaptive_st,
    adaptive_st_display = round(adaptive_st, digits),
    digits = digits
  )
}

#' Compute the soft-threshold risk function component Eb
#'
#' Mirrors the local `Eb` function in `shiny/app.R` line 155.
#'
#' @param l Soft-threshold value.
#' @param b_grid Bias grid. Defaults to `b_grid` from `shiny/grid.R`.
#'
#' @return A numeric vector with one risk component for each value of `b_grid`.
#' @export
compute_soft_threshold_risk_Eb <- function(l, b_grid = NULL) {
  if (is.null(b_grid)) {
    b_grid <- missadapt_lookup_tables()$b_grid
  }

  1 + l^2 +
    (b_grid^2 - 1 - l^2) *
      (stats::pnorm(l - b_grid) - stats::pnorm(-l - b_grid)) +
    (-b_grid - l) * stats::dnorm(l - b_grid) -
    (l - b_grid) * stats::dnorm(-l - b_grid)
}

#' Compute risk functions, max risk, and max regret
#'
#' Mirrors `shiny/app.R` lines 154-163.
#'
#' @param corr Correlation between `YU` and `YR - YU`.
#' @param st Soft-threshold cutoff.
#'
#' @return A list with `risk_function_st`, `risk_oracle`, `risk_st`, and
#'   `regret_st`.
#' @export
compute_risk_functions <- function(corr, st) {
  lookup <- missadapt_lookup_tables()
  risk_function_st <- corr^2 * compute_soft_threshold_risk_Eb(st, lookup$b_grid) +
    1 - corr^2
  risk_oracle <- corr^2 * lookup$rho_b_over_sigma + 1 - corr^2

  list(
    b_grid = lookup$b_grid,
    risk_function_st = risk_function_st,
    risk_oracle = risk_oracle,
    max_risk_st_raw = max(risk_function_st),
    max_regret_st_raw = max(risk_function_st / risk_oracle),
    risk_st = round(max(risk_function_st), 2) - 1,
    regret_st = round(max(risk_function_st / risk_oracle), 2) - 1,
    unrestricted_regret = round(1 / (1 - corr^2) - 1, 2)
  )
}

#' Look up the nonlinear adaptive regret benchmark
#'
#' Mirrors `shiny/app.R` lines 162-163 using
#' `adaptive_nonlinear_regret_grid` from `shiny/grid.R` line 70.
#'
#' @param corr Correlation between `YU` and `YR - YU`.
#'
#' @return A list with the raw lookup value and the Shiny-style regret.
#' @export
lookup_nonlinear_regret <- function(corr) {
  lookup <- missadapt_lookup_tables()
  regret_function <- stats::splinefun(
    lookup$sigma_uo_abs_grid,
    lookup$adaptive_nonlinear_regret_grid,
    method = "fmm",
    ties = mean
  )
  value <- as.numeric(regret_function(abs(corr)))

  list(
    nonlinear_regret_ratio = value,
    nonlinear_regret = round(value, 2) - 1
  )
}

#' Look up the soft-threshold FLCI critical value
#'
#' Mirrors `shiny/app.R` lines 182-187 using
#' `flci_adaptive_st_cv_grid` from `shiny/grid.R` lines 56-69.
#'
#' @param corr Correlation between `YU` and `YR - YU`.
#' @param B_FLCI Integer bias bound from 0 to 9.
#'
#' @return A list with the critical value `c_value` and the grid row used.
#' @export
lookup_flci_critical_value <- function(corr, B_FLCI = 1) {
  if (!is_scalar_number(B_FLCI) || B_FLCI < 0 || B_FLCI > 9 ||
      abs(B_FLCI - round(B_FLCI)) > .Machine$double.eps^0.5) {
    stop("B_FLCI must be an integer from 0 to 9.", call. = FALSE)
  }

  lookup <- missadapt_lookup_tables()
  B_FLCI <- as.integer(round(B_FLCI))
  row <- lookup$flci_adaptive_st_cv_grid[B_FLCI + 1L, ]
  c_function <- stats::splinefun(
    lookup$sigma_uo_signed_grid,
    row,
    method = "fmm",
    ties = mean
  )
  c_value <- as.numeric(c_function(corr))

  list(
    B_FLCI = B_FLCI,
    c_value = c_value,
    sigma_uo_grid = lookup$sigma_uo_signed_grid,
    critical_value_grid = row
  )
}

#' Compute FLCI rejection probabilities by numerical integration
#'
#' Mirrors `shiny/app.R` lines 189-201.
#'
#' @param corr Correlation between `YU` and `YR - YU`.
#' @param st Soft-threshold cutoff.
#' @param c_value FLCI critical value.
#' @param b_grid Bias grid. Defaults to `b_grid` from `shiny/grid.R`.
#'
#' @return A list with `b_grid` and `rej_prob`.
#' @export
compute_flci_rejection_probabilities <- function(corr, st, c_value, b_grid = NULL) {
  if (is.null(b_grid)) {
    b_grid <- missadapt_lookup_tables()$b_grid
  }

  corr2 <- corr^2
  if (1 - corr2 <= 0) {
    stop("FLCI integration requires 1 - corr^2 to be positive.", call. = FALSE)
  }

  rej_prob <- numeric(length(b_grid))
  denom <- sqrt(1 - corr2)

  for (j in seq_along(b_grid)) {
    b <- b_grid[[j]]
    pos <- function(t) {
      (1 - stats::pnorm((c_value - corr * (t - st - b)) / denom) +
         stats::pnorm((-c_value - corr * (t - st - b)) / denom)) *
        stats::dnorm(t - b)
    }
    neg <- function(t) {
      (1 - stats::pnorm((c_value - corr * (t + st - b)) / denom) +
         stats::pnorm((-c_value - corr * (t + st - b)) / denom)) *
        stats::dnorm(t - b)
    }
    zero <- function(t) {
      (1 - stats::pnorm((c_value - corr * (-b)) / denom) +
         stats::pnorm((-c_value - corr * (-b)) / denom)) *
        stats::dnorm(t - b)
    }

    rej_prob[[j]] <-
      stats::integrate(pos, lower = st, upper = Inf)$value +
      stats::integrate(zero, lower = -st, upper = st)$value +
      stats::integrate(neg, lower = -Inf, upper = -st)$value
  }

  list(
    b_grid = b_grid,
    rej_prob = rej_prob
  )
}

#' Compute FLCI best and worst coverage
#'
#' Mirrors `shiny/app.R` lines 211-213.
#'
#' @param rejection Output from [compute_flci_rejection_probabilities()] or a
#'   numeric rejection-probability vector.
#'
#' @return A list with best and worst coverage.
#' @export
compute_flci_coverage <- function(rejection) {
  rej_prob <- if (is.list(rejection)) rejection$rej_prob else rejection
  list(
    best_coverage = 1 - min(rej_prob),
    worst_coverage = 1 - max(rej_prob),
    best_coverage_display = 100 * round(1 - min(rej_prob), 2),
    worst_coverage_display = 100 * round(1 - max(rej_prob), 2)
  )
}

#' Make the Shiny-style summary table
#'
#' Mirrors `shiny/app.R` lines 204-216.
#'
#' @return A data frame matching the Shiny summary table.
#' @export
make_summary_table <- function(inputs,
                               variance,
                               estimates,
                               risk,
                               flci,
                               coverage) {
  data.frame(
    Estimator = c(
      "Estimate", "Std Error", "Threshold", "Max Regret",
      "Max Risk", "FLCI", "Best coverage", "Worst coverage"
    ),
    Y_U = c(
      inputs$YU,
      paste0("(", inputs$sigmaU, ")"),
      NA,
      format_percent_from_rounded(risk$unrestricted_regret),
      "0%",
      format_interval(
        inputs$YU - 1.96 * inputs$sigmaU,
        inputs$YU + 1.96 * inputs$sigmaU,
        inputs$digits
      ),
      "95%",
      "95%"
    ),
    Y_R = c(
      inputs$YR,
      paste0("(", inputs$sigmaR, ")"),
      NA,
      "Inf",
      "Inf",
      NA,
      NA,
      NA
    ),
    Soft_threshold = c(
      estimates$adaptive_st_display,
      NA,
      round(estimates$st, 2),
      format_percent_from_rounded(risk$regret_st),
      format_percent_from_rounded(risk$risk_st),
      format_interval(flci$lower, flci$upper, inputs$digits),
      paste0(format(coverage$best_coverage_display, trim = TRUE), "%"),
      paste0(format(coverage$worst_coverage_display, trim = TRUE), "%")
    ),
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
}

#' Make Shiny-style explanation text
#'
#' Mirrors `shiny/app.R` lines 257-298.
#'
#' @return A named list of explanation strings.
#' @export
make_explanation_text <- function(inputs,
                                  variance,
                                  diagnostics,
                                  estimates,
                                  risk,
                                  nonlinear_regret,
                                  flci) {
  corr_output <- paste(
    "The correlation coefficient between YU and (YR-YU) is",
    paste0(round(variance$corr, 2), ","),
    "which implies the efficient GMM estimate when YR is correctly specified is",
    estimates$GMM_display,
    "and the efficiency of YU relative to the efficient GMM estimate is",
    paste0(round(1 - variance$corr^2, 2), "."),
    "If YR is subject to potential bias, then the line labeled ''Oracle'' in the figure below illustrates the smallest possible risk that can be achieved when only a bound on the bias magnitude is known.",
    "Adaptation seeks to minimize the maximum regret, which is the worst-case deviation from this oracle risk function."
  )

  st_output <- paste(
    "The risk of this adaptive soft-threshold estimator is shown in the figure to illustrate the large efficiency gain when bias is small.",
    "The maximum regret in this case is",
    paste0(risk$regret_st * 100, "%."),
    "The closest performance one can get relative to the oracle is",
    paste0(nonlinear_regret$nonlinear_regret * 100, "%,"),
    "achieved using a fully nonlinear estimator.",
    "Soft-thresholding provides a simple approximation with minimal efficiency loss."
  )

  cv_output <- paste(
    "If the bias in YR is no larger than",
    inputs$B_FLCI,
    "*std(YR-YU), a critical value of",
    round(flci$c_value, 2),
    "(instead of 1.96) centered at the adaptive soft threshold estimate with std = sigmaU ensures 95% coverage. This CI is different from the one centered at YU due to the bias-efficiency trade-off.",
    "If the bias is unrestricted, this CI can be used with consideration of the best and worst coverage scenarios.",
    "In contrast, the CI centered at YU has 95% coverage, regardless of the bias."
  )

  if (-estimates$st < estimates$tO_display && estimates$tO_display < estimates$st) {
    estimate_output <- paste(
      "Given the relative efficiency of YU and GMM, the soft threshold that achieves optimal adaptation is",
      paste0(round(estimates$st, 2), "."),
      "Since (YR-YU)/std(YR-YU) =",
      estimates$tO_display,
      "does not exceed the threshold, the adaptive soft thresholding estimator maintains to be the GMM estimate, yielding",
      paste0(estimates$adaptive_st_display, ".")
    )
  } else if (estimates$tO_display <= -estimates$st) {
    estimate_output <- paste(
      "Given the relative efficiency of YU and GMM, the soft threshold that achieves optimal adaptation is",
      paste0(round(estimates$st, 2), "."),
      "Since (YR-YU)/std(YR-YU) =",
      estimates$tO_display,
      "is negative and below the threshold, the adaptive soft thresholding estimator translates YU towards the GMM estimate, yielding",
      paste0(estimates$adaptive_st_display, ".")
    )
  } else {
    estimate_output <- paste(
      "Given the relative efficiency of YU and GMM, the soft threshold that achieves optimal adaptation is",
      paste0(round(estimates$st, 2), "."),
      "Since (YR-YU)/std(YR-YU) =",
      estimates$tO_display,
      "is positive and above the threshold, the adaptive soft thresholding estimator translates YU towards the GMM estimate, yielding",
      paste0(estimates$adaptive_st_display, ".")
    )
  }

  list(
    corr_output = corr_output,
    estimate_output = estimate_output,
    st_output = st_output,
    cv_output = cv_output,
    sigmaO_output = paste0(
      "The bias in YR has a simple estimate YR-YU = ",
      diagnostics$bias_estimate_display,
      ". The standard error of this estimate is std(YR-YU) = ",
      diagnostics$sigmaO_display,
      "."
    ),
    warnings = diagnostics$warnings
  )
}

#' Make risk plot data
#'
#' Mirrors `shiny/app.R` lines 218-230. The Shiny app sends this data into
#' `ggplot`; this package returns it directly.
#'
#' @param risk Output from [compute_risk_functions()].
#'
#' @return A data frame with bias grid and three risk series.
#' @export
make_risk_curve_data <- function(risk) {
  b_grid_scale <- sign(risk$b_grid) * sqrt(abs(risk$b_grid))
  data.frame(
    b_grid = risk$b_grid,
    b_grid_scale = b_grid_scale,
    Y_U = rep(1, length(risk$b_grid)),
    Soft_threshold = risk$risk_function_st,
    Oracle = risk$risk_oracle,
    stringsAsFactors = FALSE
  )
}

#' Convert the MissAdapt Shiny soft-threshold calculator into one R call
#'
#' This is the user-facing package version of the Shiny app in `shiny/app.R`.
#' It does not invent a new estimator. It runs the Shiny server calculations in
#' ordinary R and returns a structured object instead of rendering a web page.
#'
#' @param YU Unrestricted estimate.
#' @param sigmaU Standard error of `YU`.
#' @param YR Restricted estimate.
#' @param sigmaR Standard error of `YR`.
#' @param VUR Covariance between `YU` and `YR`. The default `sigmaR^2` matches
#'   the Shiny app's default and the efficient-restricted covariance case.
#' @param B_FLCI Integer from 0 to 9. Bias bound in multiples of
#'   `std(YR - YU)` used for the soft-threshold FLCI.
#' @param digits Number of decimal places for Shiny-style displayed values. If
#'   `NULL`, the package uses the Shiny app rule based on `YU`.
#' @param return_plot_data Whether to include risk plot data in the returned
#'   object.
#'
#' @return An object of class `missadapt_soft_threshold`.
#' @export
missadapt_soft_threshold <- function(YU = 0.43,
                                     sigmaU = 0.14,
                                     YR = 0.26,
                                     sigmaR = 0.09,
                                     VUR = sigmaR^2,
                                     B_FLCI = 1,
                                     digits = NULL,
                                     return_plot_data = TRUE) {
  inputs <- check_missadapt_inputs(
    YU = YU,
    sigmaU = sigmaU,
    YR = YR,
    sigmaR = sigmaR,
    VUR = VUR,
    B_FLCI = B_FLCI,
    digits = digits,
    return_plot_data = return_plot_data
  )

  variance <- compute_variance_components(inputs$sigmaU, inputs$sigmaR, inputs$VUR)
  diagnostics <- compute_bias_diagnostics(
    inputs$YU,
    inputs$YR,
    inputs$sigmaU,
    inputs$sigmaR,
    variance,
    inputs$digits
  )
  soft_threshold <- lookup_soft_threshold(variance$corr)
  gmm <- compute_gmm_estimator(inputs$YU, diagnostics$YO, variance)
  estimates <- compute_soft_threshold_estimate(
    inputs$YU,
    diagnostics$YO,
    variance,
    soft_threshold$st,
    gmm$GMM,
    inputs$digits
  )
  estimates$V_GMM <- gmm$V_GMM
  estimates$se_GMM <- gmm$se_GMM

  risk <- compute_risk_functions(variance$corr, estimates$st)
  nonlinear_regret <- lookup_nonlinear_regret(variance$corr)
  flci_lookup <- lookup_flci_critical_value(variance$corr, inputs$B_FLCI)
  rejection <- compute_flci_rejection_probabilities(
    corr = variance$corr,
    st = estimates$st,
    c_value = flci_lookup$c_value,
    b_grid = risk$b_grid
  )
  coverage <- compute_flci_coverage(rejection)

  flci <- list(
    B_FLCI = inputs$B_FLCI,
    c_value = flci_lookup$c_value,
    lower = estimates$adaptive_st_display - flci_lookup$c_value * inputs$sigmaU,
    upper = estimates$adaptive_st_display + flci_lookup$c_value * inputs$sigmaU,
    lower_raw = estimates$adaptive_st - flci_lookup$c_value * inputs$sigmaU,
    upper_raw = estimates$adaptive_st + flci_lookup$c_value * inputs$sigmaU
  )

  summary_table <- make_summary_table(inputs, variance, estimates, risk, flci, coverage)
  explanation <- make_explanation_text(
    inputs,
    variance,
    diagnostics,
    estimates,
    risk,
    nonlinear_regret,
    flci
  )

  risk_curve_data <- if (inputs$return_plot_data) make_risk_curve_data(risk) else NULL

  structure(
    list(
      inputs = inputs,
      variance_components = variance,
      diagnostics = diagnostics,
      estimates = estimates,
      risk = risk,
      nonlinear_regret = nonlinear_regret,
      flci = flci,
      coverage = c(
        coverage,
        list(
          rejection_probabilities = rejection$rej_prob,
          b_grid = rejection$b_grid
        )
      ),
      summary_table = summary_table,
      explanation = explanation,
      risk_curve_data = risk_curve_data
    ),
    class = "missadapt_soft_threshold"
  )
}

#' @export
print.missadapt_soft_threshold <- function(x, ...) {
  cat("MissAdapt soft-threshold result\n")
  cat("  Adaptive soft-threshold estimate:",
      x$estimates$adaptive_st_display, "\n")
  cat("  Threshold:", round(x$estimates$st, 2), "\n")
  cat("  FLCI:",
      format_interval(x$flci$lower, x$flci$upper, x$inputs$digits), "\n")
  cat("  Best/Worst coverage:",
      paste0(x$coverage$best_coverage_display, "%"),
      "/",
      paste0(x$coverage$worst_coverage_display, "%"),
      "\n")
  invisible(x)
}

#' @export
summary.missadapt_soft_threshold <- function(object, ...) {
  object$summary_table
}

#' @export
plot.missadapt_soft_threshold <- function(x, ...) {
  if (is.null(x$risk_curve_data)) {
    stop("No risk_curve_data was returned. Re-run with return_plot_data = TRUE.",
         call. = FALSE)
  }

  dat <- x$risk_curve_data
  ylim <- range(c(dat$Y_U, dat$Soft_threshold, dat$Oracle), finite = TRUE)
  plot(
    dat$b_grid_scale,
    dat$Y_U,
    type = "l",
    lty = 1,
    col = "gray40",
    xlab = "b/std(YR-YU)",
    ylab = "Risk (MSE) Relative to sigmaU^2",
    ylim = ylim,
    ...
  )
  lines(dat$b_grid_scale, dat$Soft_threshold, lty = 1, col = "#56B4E9")
  lines(dat$b_grid_scale, dat$Oracle, lty = 2, col = "#009E73")
  legend(
    "topright",
    legend = c("Y_U", "Adaptive soft-threshold", "Oracle"),
    col = c("gray40", "#56B4E9", "#009E73"),
    lty = c(1, 1, 2),
    bty = "n"
  )
  invisible(x)
}
