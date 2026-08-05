# MissAdapt

MissAdapt provides an R-function interface to the adaptive soft-threshold calculations implemented in the original MissAdapt Shiny app.


## Overview

The package addresses a common robustness-efficiency trade-off. An unrestricted estimate, `YU`, is treated as robust to a potentially invalid restriction, while a restricted estimate, `YR`, may be more precise when that restriction is correct but biased when it is not. The adaptive soft-threshold rule uses the difference between the two estimates, their standard errors, and their covariance to construct a single estimate.

In addition to the point estimate, the package returns the soft threshold, normalized risk and regret calculations, a fixed-length confidence interval (FLCI), coverage calculations, and the data used for the risk plot. The calculations are exposed as ordinary R objects, so the method can be used without launching a Shiny interface.

## Installation

The R package is currently stored in the `MissAdaptRPackage` subdirectory of the GitHub repository. The `subdir` argument is therefore required when installing directly from GitHub:

```r
install.packages("remotes")
remotes::install_github(
  "LICHUXUAN-nb/MissAdapt-R-Package",
  subdir = "MissAdaptRPackage"
)
```

To install from a cloned or downloaded copy instead, point `install.packages()` to the inner directory that contains `DESCRIPTION`:

```r
install.packages(
  "/path/to/MissAdapt-R-Package/MissAdaptRPackage",
  repos = NULL,
  type = "source"
)
```

## Example

The default arguments reproduce the example included in the Shiny app:

```r
library(MissAdapt)

fit <- missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)

print(fit)
```

```text
MissAdapt soft-threshold result
  Adaptive soft-threshold estimate: 0.36
  Threshold: 0.64
  FLCI: [0.11,0.61]
  Best/Worst coverage: 97% / 89%
```

`summary()` returns the table corresponding to the main Shiny output, while `plot()` draws the normalized risk curves:

```r
summary(fit)
plot(fit)
```

The individual result components remain available for further analysis:

```r
fit$estimates
fit$risk
fit$flci
fit$coverage
head(fit$risk_curve_data)
```

## Main output

`missadapt_soft_threshold()` returns an object of class `missadapt_soft_threshold`. Its main components are:

| Component | Contents |
|---|---|
| `inputs` | Checked inputs and display settings |
| `variance_components` | Variances, covariance terms, correlation, and relative efficiency |
| `diagnostics` | The estimate difference, over-identification statistic, and input warnings |
| `estimates` | The GMM estimate, threshold, soft-threshold adjustment, and adaptive estimate |
| `risk` | Soft-threshold and oracle risk curves, maximum risk, and regret |
| `nonlinear_regret` | A lookup-based regret benchmark for the fully nonlinear estimator |
| `flci` | FLCI critical value and interval endpoints |
| `coverage` | Best- and worst-case coverage and rejection probabilities on the packaged bias grid |
| `summary_table` | The table returned by `summary()` |
| `explanation` | Text corresponding to the explanatory output in the Shiny app |
| `risk_curve_data` | Data used by `plot()`; `NULL` when `return_plot_data = FALSE` |

See `?missadapt_soft_threshold` for the complete function interface.

## Functions and audit trail

Most users only need `missadapt_soft_threshold()`. The intermediate helpers are also exported because this package was designed to keep the Shiny calculation blocks auditable. These include:

- `compute_variance_components()` and `compute_bias_diagnostics()` for the covariance structure and over-identification diagnostics;
- `lookup_soft_threshold()`, `compute_gmm_estimator()`, and `compute_soft_threshold_estimate()` for the point estimate;
- `compute_risk_functions()` and `lookup_nonlinear_regret()` for risk and regret calculations;
- `lookup_flci_critical_value()`, `compute_flci_rejection_probabilities()`, and `compute_flci_coverage()` for the interval and coverage calculations.

The complete helper interface is documented in `?helper-functions`. A detailed block-by-block mapping is provided in [docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md](docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md).

## Relationship to the Shiny app

The package follows the calculation order in [`shiny/app.R`](shiny/app.R). The lookup values used for the threshold, oracle risk, FLCI critical value, and nonlinear regret benchmark come from [`shiny/grid.R`](shiny/grid.R). An identical packaged copy is stored at [`inst/extdata/shiny-grid.R`](inst/extdata/shiny-grid.R) so that the values remain available after installation.

The package replaces the web interface with a single R call and structured output. It does not attempt to reproduce the Shiny page layout. No Zenodo code or lookup table was used in this conversion.

## Methodological context

The underlying robustness-efficiency problem and adaptive estimation framework are discussed in [Armstrong, Kline, and Sun (2023), *Adapting to Misspecification*](https://arxiv.org/pdf/2305.14265.pdf). The upstream repository README is preserved in [README_original_context.md](README_original_context.md).

The current package implements the adaptive soft-threshold point estimator used by the Shiny app. The fully nonlinear adaptive estimator discussed in the paper is not implemented as a point estimator here. `lookup_nonlinear_regret()` supplies only its regret benchmark for comparison.

## Current status

- `B_FLCI` must be an integer from 0 to 9, matching the rows available in `shiny/grid.R`.
- Thresholds and critical values are obtained by spline interpolation over the packaged grids. Inputs outside the tabulated correlation range are recorded in `diagnostics$warnings` and should be interpreted cautiously.
- The repository does not currently include a package-specific `CITATION` file. The paper above should be cited for the methodology.
- The local `LICENSE` file asks users to check the upstream MissAdapt licensing terms before redistributing this conversion.
