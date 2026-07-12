test_that("default calculation matches the Shiny server formula blocks", {
  result <- missadapt_soft_threshold()

  YU <- 0.43
  sigmaU <- 0.14
  YR <- 0.26
  sigmaR <- 0.09
  VUR <- sigmaR^2
  B_FLCI <- 1

  VU <- sigmaU^2
  VR <- sigmaR^2
  VO <- VR - 2 * VUR + VU
  VUO <- VUR - VU
  corr <- VUO / sqrt(VO) / sqrt(VU)

  lookup <- MissAdapt:::missadapt_lookup_tables()
  st_function <- splinefun(
    lookup$sigma_uo_abs_grid,
    lookup$st_thresholds_grid,
    method = "fmm",
    ties = mean
  )
  st <- st_function(abs(corr))

  YO <- YR - YU
  tO <- YO / sqrt(VO)
  GMM <- YU - VUO / VO * YO
  adaptive_st <- VUO / sqrt(VO) *
    ((tO > st) * (tO - st) + (tO < -st) * (tO + st)) + GMM

  Eb <- function(l) {
    1 + l^2 +
      (lookup$b_grid^2 - 1 - l^2) *
      (pnorm(l - lookup$b_grid) - pnorm(-l - lookup$b_grid)) +
      (-lookup$b_grid - l) * dnorm(l - lookup$b_grid) -
      (l - lookup$b_grid) * dnorm(-l - lookup$b_grid)
  }
  risk_function_st <- corr^2 * Eb(st) + 1 - corr^2
  risk_oracle <- corr^2 * lookup$rho_b_over_sigma + 1 - corr^2
  regret_st <- round(max(risk_function_st / risk_oracle), 2) - 1

  cv_function <- splinefun(
    lookup$sigma_uo_signed_grid,
    lookup$flci_adaptive_st_cv_grid[B_FLCI + 1, ],
    method = "fmm",
    ties = mean
  )
  c_value <- cv_function(corr)

  expect_equal(result$estimates$st, as.numeric(st), tolerance = 1e-12)
  expect_equal(result$estimates$adaptive_st, as.numeric(adaptive_st), tolerance = 1e-12)
  expect_equal(result$risk$regret_st, as.numeric(regret_st), tolerance = 1e-12)
  expect_equal(result$flci$c_value, as.numeric(c_value), tolerance = 1e-12)
})
