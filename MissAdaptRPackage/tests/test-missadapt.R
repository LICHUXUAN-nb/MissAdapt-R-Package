library(MissAdapt)

result <- missadapt_soft_threshold()

stopifnot(inherits(result, "missadapt_soft_threshold"))
stopifnot(all.equal(result$inputs$YU, 0.43))
stopifnot(all.equal(result$inputs$sigmaU, 0.14))
stopifnot(all.equal(result$inputs$YR, 0.26))
stopifnot(all.equal(result$inputs$sigmaR, 0.09))
stopifnot(all.equal(result$inputs$VUR, 0.09^2))

stopifnot(all.equal(result$variance_components$VU, 0.14^2))
stopifnot(all.equal(result$variance_components$VR, 0.09^2))
stopifnot(all.equal(result$diagnostics$YO, -0.17))

stopifnot(all.equal(result$estimates$st, 0.640190043482448, tolerance = 1e-10))
stopifnot(all.equal(result$estimates$tO, -1.585258174008533, tolerance = 1e-10))
stopifnot(all.equal(result$estimates$GMM, 0.26, tolerance = 1e-12))
stopifnot(all.equal(result$estimates$adaptive_st, 0.361347266220480, tolerance = 1e-10))

stopifnot(all.equal(result$risk$regret_st, 0.45, tolerance = 1e-12))
stopifnot(all.equal(result$risk$risk_st, 0.24, tolerance = 1e-12))
stopifnot(all.equal(result$flci$c_value, 1.767630021270413, tolerance = 1e-10))

stopifnot(nrow(result$summary_table) == 8L)
stopifnot(all(c("Estimator", "Y_U", "Y_R", "Soft_threshold") %in% names(result$summary_table)))

if (!is.null(result$risk_curve_data)) {
  stopifnot(nrow(result$risk_curve_data) == length(result$risk$b_grid))
  stopifnot(all(c("b_grid", "b_grid_scale", "Y_U", "Soft_threshold", "Oracle") %in%
                  names(result$risk_curve_data)))
}
