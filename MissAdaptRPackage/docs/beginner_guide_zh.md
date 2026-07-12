# MissAdapt Shiny 转 R package 初学者审计指南

本文档解释本次转换做了什么、没有做什么，以及如何逐步检查旧 Shiny app 和新 R package 是否对应。请把它当作一份审计笔记，而不是论文推导。

## 1. Overall goal

本次任务的目标很窄：把当前 GitHub Shiny app 里的计算逻辑拆成普通 R 函数。它不是发明新的 estimator，也不是重写 Armstrong, Kline, and Sun 的整篇论文。

旧 Shiny app 的使用方式是：

1. 用户在网页上输入 `YU`、`sigmaU`、`YR`、`sigmaR`、`VUR`，并选择 `B_FLCI`。
2. 用户点击 `Adapt` 按钮。
3. Shiny server 在后台计算 adaptive soft-threshold estimate、risk、regret、FLCI、coverage。
4. 网页显示 summary table、解释文字和 risk plot。

新 R package 的使用方式是：

```r
result <- missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)
```

然后用户不需要点网页按钮，可以直接在 R 里看结果：

```r
result$summary_table
result$explanation
result$risk_curve_data
```

所以，旧 Shiny app 和新 R package 的区别是界面不同：

| 旧 Shiny app | 新 R package |
|---|---|
| 网页输入框收集参数 | R 函数参数收集参数 |
| 点击按钮触发计算 | 调用 `missadapt_soft_threshold()` 触发计算 |
| 网页表格显示结果 | `result$summary_table` 返回表格 |
| 网页文字解释结果 | `result$explanation` 返回文字 |
| 网页画图 | `result$risk_curve_data` 返回画图数据，也可以 `plot(result)` |

重要边界：本 package 的 lookup table 来自当前 GitHub Shiny app 的 `shiny/grid.R`。没有使用 Zenodo 文件、Zenodo lookup table 或 Zenodo replication code。

## 2. File map

| File | New/Modified | Purpose | Why this file exists | Should the user edit it? |
|---|---|---|---|---|
| `shiny/app.R` | New source snapshot | 保存从 GitHub 下载的原 Shiny app | 它是本次转换的主要 source of truth | 不建议编辑。若 upstream Shiny app 更新，应重新下载并重新审计 |
| `shiny/grid.R` | New source snapshot | 保存 Shiny app 使用的 lookup table | soft-threshold、oracle risk、FLCI critical value、nonlinear regret 都来自这里 | 不建议编辑。改动会改变计算结果 |
| `README.md` | New source snapshot | 保存 GitHub README 作为背景说明 | 只用于理解 app 背景，不作为实现 shortcut | 通常不需要编辑 |
| `inst/extdata/shiny-grid.R` | New | `shiny/grid.R` 的 package 内部副本 | R package 安装后不能可靠地用 `source("grid.R")` 找到工作目录里的文件，所以把 lookup table 放进 package | 不建议编辑。它应与 `shiny/grid.R` 保持一致 |
| `DESCRIPTION` | New | R package 元数据 | 告诉 R 包名、版本、依赖、编码、license 文件等信息 | 初学者一般不需要编辑，除非改包名、版本或依赖 |
| `NAMESPACE` | New | 控制哪些函数对用户可见 | 导出主函数和审计用 helper functions，并声明用到的 base graphics/stats 函数 | 初学者一般不需要编辑 |
| `LICENSE` | New | 本地转换包的 license 说明 | 本转换用于研究审计和学习，并提示重新分发前检查 upstream license | 不建议随便编辑 |
| `R/missadapt-soft-threshold.R` | New | package 的主要 R 代码 | 把 `shiny/app.R` 的 server calculation 拆成多个函数 | 如果要改计算逻辑，必须先对照 `shiny/app.R` 审计 |
| `man/MissAdapt-package.Rd` | New | package 帮助页 | 让 `?MissAdapt` 有基本说明 | 初学者一般不需要编辑 |
| `man/missadapt_soft_threshold.Rd` | New | 主函数帮助页 | 让 `?missadapt_soft_threshold` 能解释参数和返回值 | 初学者一般不需要编辑 |
| `man/helper-functions.Rd` | New | helper functions 帮助页 | 让导出的 helper functions 有文档，避免 R package check 报缺文档 | 初学者一般不需要编辑 |
| `tests/test-missadapt.R` | New | base R 自动测试 | 不依赖 `testthat`，检查默认 Shiny 输入下的关键数值 | 可以作为学习材料阅读，不建议改 |
| `tests/testthat/test-shiny-equivalence.R` | New | testthat 风格的 Shiny 等价测试 | 如果安装了 `testthat`，可手动运行，用原 Shiny 公式重算并对比 package 输出 | 可以阅读学习；默认 check 不强制依赖 testthat |
| `docs/beginner_guide_zh.md` | New | 本中文审计指南 | 给初学者解释文件、函数、公式、映射和验证方法 | 可以编辑补充自己的学习笔记 |

## 3. Old Shiny code to new package code mapping

下表按 `shiny/app.R` 的逻辑顺序列出旧代码块和新函数的对应关系。这里的 line number 指本 workspace 中 `shiny/app.R` 和 `shiny/grid.R` 的行号。

| Shiny block | What it did in the Shiny app | New function | What the new function returns |
|---|---|---|---|
| `shiny/app.R` lines 25-45: numeric inputs `YU`, `sigmaU`, `YR`, `sigmaR`, `VUR`, slider `B_FLCI` | 收集用户输入。`VUR` 的默认值在 UI 里是 `0.09^2`，server 里会随 `sigmaR` 更新为 `sigmaR^2` | `check_missadapt_inputs()` and `missadapt_soft_threshold()` arguments | 标准化后的 `inputs` list，包括 `YU`、`sigmaU`、`YR`、`sigmaR`、`VUR`、`B_FLCI`、`digits` |
| `shiny/app.R` lines 86-91 | 当 `sigmaR` 变化时，把 `VUR` 默认更新为 `sigmaR^2` | `missadapt_soft_threshold(VUR = sigmaR^2)` | 主函数默认参数直接表达同一个规则 |
| `shiny/app.R` lines 97-113 | 显示 bias estimate、`std(YR-YU)`、correlation、relative efficiency | `compute_bias_diagnostics()` plus `compute_variance_components()` | `YO`、`sigmaO`、`corr`、`relative_efficiency` 和 warning text |
| `shiny/app.R` lines 135-139: calculation of `VU`, `VR`, `VO`, `VUO`, `corr` | 把 standard errors 和 covariance 转换成 variance/correlation pieces | `compute_variance_components()` | `VU`, `VR`, `VO`, `sigmaO`, `VUO`, `corr`, `relative_efficiency` |
| `shiny/app.R` lines 146-147: calculation of `YO`, `tO` | 计算 over-identification difference 和 test statistic | `compute_bias_diagnostics()` and `compute_soft_threshold_estimate()` | `YO = YR - YU`, `tO = YO / sigmaO` |
| `shiny/app.R` line 148: calculation of `GMM` and `V_GMM` | 在 restriction 正确时计算 efficient GMM estimate | `compute_gmm_estimator()` | `GMM`, `V_GMM`, `se_GMM` |
| `shiny/app.R` lines 141-144 and `shiny/grid.R` lines 1-13: interpolation of `st` | 用 `corr` 在 `st_thresholds_grid` 上插值得到 soft-threshold cutoff | `lookup_soft_threshold()` | `st` 和插值使用的 grid |
| `shiny/app.R` line 149: adaptive soft-threshold estimate | 对 `tO` 做 soft-thresholding，然后从 `GMM` 调整得到 `adaptive_st` | `soft_threshold_delta()` and `compute_soft_threshold_estimate()` | `delta`, raw `adaptive_st`, displayed `adaptive_st_display` |
| `shiny/app.R` lines 154-158 and `shiny/grid.R` lines 15-47: risk and oracle risk | 用 `Eb(st)` 计算 soft-threshold risk，用 `rho_b_over_sigma` 计算 oracle risk | `compute_soft_threshold_risk_Eb()` and `compute_risk_functions()` | `risk_function_st`, `risk_oracle`, `risk_st`, `regret_st` |
| `shiny/app.R` lines 160-161: max risk and max regret | 取 risk curve 最大值和相对 oracle 的最大比值 | `compute_risk_functions()` | `max_risk_st_raw`, `max_regret_st_raw`, Shiny-style rounded `risk_st`, `regret_st` |
| `shiny/app.R` lines 162-163 and `shiny/grid.R` line 70: nonlinear adaptive regret lookup | 插值得到 fully nonlinear adaptive estimator 的 regret benchmark | `lookup_nonlinear_regret()` | `nonlinear_regret_ratio`, `nonlinear_regret` |
| `shiny/app.R` lines 182-187 and `shiny/grid.R` lines 56-69: FLCI critical value | 根据 `B_FLCI` 和 signed `corr` 插值得到 critical value `c` | `lookup_flci_critical_value()` | `B_FLCI`, `c_value`, used grid row |
| `shiny/app.R` lines 189-201: numerical integration for coverage | 对每个 `b_grid` 值积分，得到 rejection probability | `compute_flci_rejection_probabilities()` | `b_grid`, `rej_prob` |
| `shiny/app.R` lines 211-213: best and worst coverage | 用 `rej_prob` 计算 best coverage 和 worst coverage | `compute_flci_coverage()` | `best_coverage`, `worst_coverage` and display percentages |
| `shiny/app.R` lines 204-216: creation of summary table | 生成网页上的 result table | `make_summary_table()` | `summary_table` data frame |
| `shiny/app.R` lines 257-298: creation of explanation text | 生成网页上的解释文字 | `make_explanation_text()` | `explanation` list |
| `shiny/app.R` lines 218-230: creation of risk plot data | 生成 `ggplot` 需要的 risk curve data | `make_risk_curve_data()` | `risk_curve_data` data frame |
| `shiny/app.R` lines 232-255: render risk plot | 在网页上画图 | `plot.missadapt_soft_threshold()` | base R plot，或用户自己用 `risk_curve_data` 画图 |

## 4. R package basics for this project

### `DESCRIPTION` does what?

`DESCRIPTION` 是 R package 的身份证。对本 package 来说，它告诉 R：

| Field | Meaning in this project |
|---|---|
| `Package: MissAdapt` | 包名是 `MissAdapt` |
| `Version: 0.1.0` | 当前是第一次本地转换版本 |
| `Description` | 说明这是 Shiny soft-threshold calculator 的 package conversion |
| `Imports: graphics, stats` | 代码里用到 `stats::splinefun`、`stats::pnorm`、`stats::dnorm`、`stats::integrate`，以及 base graphics plot functions |
| `Encoding: UTF-8` | 因为项目里有中文文档，需要 UTF-8 |

它不是计算公式文件。改 `DESCRIPTION` 不会改变 estimator，只会改变 package 元信息。

### `NAMESPACE` does what?

`NAMESPACE` 控制用户能直接调用哪些函数。例如：

```r
missadapt_soft_threshold()
compute_variance_components(0.14, 0.09, 0.09^2)
```

这些函数能被调用，是因为它们在 `NAMESPACE` 里被 `export()`。如果一个函数没有 export，用户通常不能用 `MissAdapt::function_name()` 直接调用。

本项目故意导出很多 helper functions，因为你是初学者，需要能逐步审计每一块，而不是只看到一个黑箱主函数。

### `R/` folder does what?

`R/` 文件夹存放 package 的 R 函数。这里的主要文件是：

```text
R/missadapt-soft-threshold.R
```

它不是 Shiny app，不创建网页，不用 `renderTable()` 或 `renderText()`。它只做计算，并把结果存在 R object 里。

### `man/` folder does what?

`man/` 文件夹存放 R 帮助文档。比如安装 package 后可以运行：

```r
?missadapt_soft_threshold
?compute_variance_components
```

这些帮助页来自 `.Rd` 文件。它们让 `R CMD check` 知道导出的函数不是“没有文档的函数”。

### roxygen2 comments are what?

很多 R package 会在 `R/` 代码上方写 `#'` 开头的 roxygen2 注释，然后用 `roxygen2` 自动生成 `man/` 和 `NAMESPACE`。本 package 的代码里保留了类似 roxygen2 风格的注释，方便阅读。

但本地 R 环境没有安装 `roxygen2`，所以这次手写了 `NAMESPACE` 和 `man/*.Rd`。这不影响计算，只是文档生成方式不同。

### `tests/testthat/` does what?

`tests/testthat/` 是 R package 常见的测试文件夹。这里有：

```text
tests/testthat/test-shiny-equivalence.R
```

它用 testthat 风格重新写了一遍 Shiny default input 的关键公式，然后对比 package 输出。因为本地环境没有安装 `testthat`，自动 package check 使用的是不依赖额外包的：

```text
tests/test-missadapt.R
```

如果你以后安装了 `testthat`，可以手动学习并运行 `tests/testthat/test-shiny-equivalence.R`。

### Why `grid.R` cannot simply be sourced from the Shiny folder using `source("grid.R")`

在 Shiny app 里，`source("grid.R")` 可以工作，是因为 app 启动时 working directory 通常就是 `shiny/` 文件夹。

但是 R package 被安装以后，用户可能在任何地方运行：

```r
library(MissAdapt)
missadapt_soft_threshold()
```

这时 working directory 可能是 Desktop、project folder、RStudio session folder，甚至是临时 check folder。`source("grid.R")` 会去当前 working directory 找 `grid.R`，很容易找不到文件，或者更糟糕，读到另一个同名文件。

所以本 package 把 lookup table 放在：

```text
inst/extdata/shiny-grid.R
```

代码用 package 内部路径读取它：

```r
system.file("extdata", "shiny-grid.R", package = "MissAdapt")
```

这样无论用户从哪里调用 package，都能找到同一份 lookup table。

### Why lookup tables should live inside the package

lookup table 是计算结果的一部分，不是临时数据。如果 package 没有带上 `grid.R`，用户安装 package 后就无法重现 Shiny app 的 `st`、oracle risk、FLCI critical value 和 nonlinear regret。

因此：

1. `shiny/grid.R` 保存原始 source snapshot。
2. `inst/extdata/shiny-grid.R` 是 package 安装时携带的内部副本。
3. `R/missadapt-soft-threshold.R` 从内部副本读取 table。

这让计算更稳定，也让你能检查 package 是否真的使用了 GitHub Shiny app 的 lookup values。

## 5. Main user-facing function

主函数是：

```r
missadapt_soft_threshold()
```

它对应旧 Shiny app 里的“输入参数，加按钮，输出结果”的整个 server 计算。

### Arguments

| Argument | Plain English meaning | Old Shiny input | Mathematical meaning | What value to pass |
|---|---|---|---|---|
| `YU` | unrestricted estimate，较稳健但通常较不精确的估计值 | `numericInput("YU")` at `shiny/app.R` line 26 | `Y_U` | 一个数字，例如 `0.43` |
| `sigmaU` | `YU` 的 standard error | `numericInput("sigmaU")` at line 27 | `sigma_U`，所以 `VU = sigmaU^2` | 正数，例如 `0.14` |
| `YR` | restricted estimate，restriction 正确时更精确但可能有 bias 的估计值 | `numericInput("YR")` at line 30 | `Y_R` | 一个数字，例如 `0.26` |
| `sigmaR` | `YR` 的 standard error | `numericInput("sigmaR")` at line 31 | `sigma_R`，所以 `VR = sigmaR^2` | 正数，例如 `0.09` |
| `VUR` | `YU` 和 `YR` 的 covariance | `numericInput("VUR")` at lines 33-35 | `Cov(Y_U, Y_R)` | 一个数字。默认 `sigmaR^2` |
| `B_FLCI` | FLCI 使用的 bias bound，单位是 `std(YR-YU)` | `sliderInput("slider")` at lines 41-45 | `B` in `|b / sigmaO| <= B` | `0` 到 `9` 的整数 |
| `digits` | 输出表格中四舍五入的小数位数 | Shiny line 150 用 `YU` 推断 | 不是数学参数，只控制显示 | 默认 `NULL`，表示模仿 Shiny |
| `return_plot_data` | 是否返回 risk plot 数据 | Shiny 直接画图，不返回数据 | 不是数学参数，只控制输出对象大小 | 默认 `TRUE` |

### Default `VUR = sigmaR^2`

`VUR = sigmaR^2` 是 Shiny app 的默认设定。app 在 `shiny/app.R` lines 86-91 会把 `VUR` 更新成 `input$sigmaR^2`。

直观解释：

1. `YR` 是 restricted model 下的 efficient estimator。
2. `YU` 和 `YR` 来自同一批数据。
3. 在 Hausman-style setting 中，restricted efficient estimator 和 unrestricted estimator 的 covariance 可以设为 restricted estimator 的 variance。

如果 `YU` 和 `YR` 来自完全独立的数据集，用户可以设置：

```r
VUR = 0
```

这会改变 `VO`、`corr`、threshold、risk、FLCI 和 coverage，所以一定要根据研究设计谨慎选择。

## 6. Output object explanation

主函数返回一个 list，并带有 class：

```r
class(result)
# "missadapt_soft_threshold"
```

建议先运行：

```r
result <- missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)
```

### `inputs`

包含用户输入和 package 使用的显示设置。

```r
result$inputs
```

它连接旧 Shiny input panel。你可以检查这里的值是否与你在网页上输入的一致。

### `variance_components`

包含：

```r
result$variance_components$VU
result$variance_components$VR
result$variance_components$VO
result$variance_components$sigmaO
result$variance_components$VUO
result$variance_components$corr
```

它对应 `shiny/app.R` lines 135-139，是后续所有计算的基础。

### `diagnostics`

包含 `YO`、`tO`、bias estimate、correlation display、relative efficiency 和 warnings。

```r
result$diagnostics
```

它对应网页上方 `sigmaO` UI 里的诊断文字。

### `estimates`

包含：

```r
result$estimates$GMM
result$estimates$st
result$estimates$delta
result$estimates$adaptive_st
result$estimates$adaptive_st_display
```

这是 point estimate 部分，对应网页 summary table 的 `Soft_threshold` estimate。

### `risk`

包含：

```r
result$risk$risk_function_st
result$risk$risk_oracle
result$risk$risk_st
result$risk$regret_st
```

它对应网页表格里的 `Max Risk`、`Max Regret`，以及 risk plot 的两条主要曲线。

### `nonlinear_regret`

包含 fully nonlinear adaptive estimator 的 lookup benchmark。

```r
result$nonlinear_regret
```

Shiny app 只把它放进解释文字里，用来说明 soft-thresholding 与 fully nonlinear estimator 的 regret 差距。

### `flci`

包含：

```r
result$flci$c_value
result$flci$lower
result$flci$upper
```

它对应 Shiny summary table 里的 FLCI。

### `coverage`

包含：

```r
result$coverage$best_coverage
result$coverage$worst_coverage
result$coverage$rejection_probabilities
```

它对应 Shiny summary table 的 best coverage 和 worst coverage。

### `summary_table`

对应网页表格：

```r
result$summary_table
```

示例输出里会看到 `Y_U`、`Y_R`、`Soft_threshold` 三列。

### `explanation`

对应网页上的解释文字：

```r
result$explanation
```

它包含 `corr_output`、`estimate_output`、`st_output`、`cv_output`。

### `risk_curve_data`

对应网页 plot 的数据：

```r
head(result$risk_curve_data)
```

如果你想自己用 base R 或 ggplot2 画图，可以从这里开始。package 也提供：

```r
plot(result)
```

### Required example commands

```r
result <- missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)

result$summary_table
result$explanation
result$risk_curve_data
```

## 7. Subfunction-by-subfunction explanation

这一节逐个解释 helper function。每个 helper 都来自 `shiny/app.R` 的一个逻辑块。

### `check_missadapt_inputs()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `YU`, `sigmaU`, `YR`, `sigmaR`, `VUR`, `B_FLCI`, `digits`, `return_plot_data` |
| Outputs | 标准化后的 input list |
| Plain-language computation | 检查输入是不是有限数字，standard errors 是否为正，`B_FLCI` 是否为 0 到 9 的整数 |
| Shiny block replaced | `shiny/app.R` lines 129-134 and line 184 |
| Formula | 不是 estimator 公式，是输入合法性检查 |
| Why separated | 防止后续公式收到无效输入 |
| What goes wrong if incorrect | `sqrt(VO)` 可能变成 NaN，插值可能超出 grid，coverage integration 可能失败 |
| How to verify | `check_missadapt_inputs(0.43, 0.14, 0.26, 0.09, 0.09^2, 1)` |

### `compute_variance_components()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `sigmaU`, `sigmaR`, `VUR` |
| Outputs | `VU`, `VR`, `VO`, `sigmaO`, `VUO`, `corr`, `relative_efficiency` |
| Plain-language computation | 把 standard errors 和 covariance 转成 variance/correlation pieces |
| Shiny block replaced | `shiny/app.R` lines 135-139 |
| Formula | `VU = sigmaU^2`, `VR = sigmaR^2`, `VO = VR - 2 VUR + VU`, `VUO = VUR - VU`, `corr = VUO / sqrt(VO) / sqrt(VU)` |
| Why separated | 后面 threshold、GMM、risk、FLCI 都依赖这些值 |
| What goes wrong if incorrect | `corr` 错了会导致 threshold、risk、coverage 全部错 |
| How to verify | `compute_variance_components(0.14, 0.09, 0.09^2)` |

### `compute_bias_diagnostics()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `YU`, `YR`, `sigmaU`, `sigmaR`, `variance`, `digits` |
| Outputs | `YO`, `tO`, display versions, warnings |
| Plain-language computation | 计算 `YR - YU` 这个 bias proxy，并除以 standard error 得到 over-ID statistic |
| Shiny block replaced | `shiny/app.R` lines 93-125 and lines 146-147 |
| Formula | `YO = YR - YU`, `tO = YO / sigmaO` |
| Why separated | 诊断文字和 estimator 都要用 `YO`、`tO` |
| What goes wrong if incorrect | 会把 bias 方向和 threshold branch 判断弄反 |
| How to verify | `v <- compute_variance_components(0.14, 0.09, 0.09^2); compute_bias_diagnostics(0.43, 0.26, 0.14, 0.09, v)` |

### `lookup_soft_threshold()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `corr` |
| Outputs | `st` |
| Plain-language computation | 根据 `abs(corr)` 在 `shiny/grid.R` 的 threshold grid 上插值 |
| Shiny block replaced | `shiny/app.R` lines 141-144, `shiny/grid.R` lines 1-13 |
| Formula | `st = spline(abs(corr))` |
| Why separated | threshold 是 lookup，不是即时推导出来的常数 |
| What goes wrong if incorrect | soft-threshold estimate、risk、coverage 都会错 |
| How to verify | `lookup_soft_threshold(compute_variance_components(0.14, 0.09, 0.09^2)$corr)$st` |

### `soft_threshold_delta()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `tO`, `st` |
| Outputs | `delta` |
| Plain-language computation | 如果 `tO` 在 threshold 内，返回 0；如果超过 threshold，只保留超过的部分 |
| Shiny block replaced | `shiny/app.R` line 149 inner expression |
| Formula | `delta = (tO > st)(tO - st) + (tO < -st)(tO + st)` |
| Why separated | 这是 soft-thresholding 的核心小公式 |
| What goes wrong if incorrect | estimator 会错误地偏向 `YU` 或 `GMM` |
| How to verify | `soft_threshold_delta(-1.585258174, 0.640190043)` |

### `compute_gmm_estimator()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `YU`, `YO`, `variance` |
| Outputs | `GMM`, `V_GMM`, `se_GMM` |
| Plain-language computation | 在 restriction 正确时组合信息，得到 efficient estimate |
| Shiny block replaced | `shiny/app.R` line 148 |
| Formula | `GMM = YU - VUO / VO * YO`, `V_GMM = VU - VUO^2 / VO` |
| Why separated | GMM 是 adaptive estimate 的中心点 |
| What goes wrong if incorrect | soft-threshold estimate 的 anchor 会错 |
| How to verify | 默认输入下 `GMM` 应为 `0.26` |

### `compute_soft_threshold_estimate()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `YU`, `YO`, `variance`, `st`, `GMM`, `digits` |
| Outputs | `tO`, `delta`, raw/display `adaptive_st` |
| Plain-language computation | 先 soft-threshold `tO`，再把 adjustment 加到 `GMM` |
| Shiny block replaced | `shiny/app.R` lines 146-153 |
| Formula | `adaptive_st = GMM + VUO / sigmaO * delta(tO, st)` |
| Why separated | 这是用户最关心的 point estimate |
| What goes wrong if incorrect | summary table 的 main estimate 会错 |
| How to verify | 默认输入下 raw `adaptive_st` 应约为 `0.3613473`，显示为 `0.36` |

### `compute_soft_threshold_risk_Eb()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `l`, optional `b_grid` |
| Outputs | 每个 bias grid 上的 `Eb(l)` |
| Plain-language computation | 计算 soft-threshold estimator 在不同 bias 下的 normalized risk component |
| Shiny block replaced | `shiny/app.R` line 155 |
| Formula | app 里 `Eb <- function(l) ...` 的同一公式 |
| Why separated | risk function 复杂，单独拆出更好检查 |
| What goes wrong if incorrect | max risk 和 max regret 会错 |
| How to verify | `head(compute_soft_threshold_risk_Eb(result$estimates$st))` |

### `compute_risk_functions()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `corr`, `st` |
| Outputs | `risk_function_st`, `risk_oracle`, `risk_st`, `regret_st` |
| Plain-language computation | 计算 adaptive soft-threshold risk curve 和 oracle risk curve，再取最大 risk/regret |
| Shiny block replaced | `shiny/app.R` lines 154-163 |
| Formula | `risk_function_st = corr^2 * Eb(st) + 1 - corr^2`, `risk_oracle = corr^2 * rho_b_over_sigma + 1 - corr^2` |
| Why separated | table 和 plot 都需要 risk curve |
| What goes wrong if incorrect | plot 和 summary table 会同时错 |
| How to verify | 默认输入下 `result$risk$regret_st` 应为 `0.45` |

### `lookup_nonlinear_regret()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `corr` |
| Outputs | nonlinear regret ratio and Shiny-style regret |
| Plain-language computation | 用 `adaptive_nonlinear_regret_grid` 插值，得到 fully nonlinear estimator benchmark |
| Shiny block replaced | `shiny/app.R` lines 162-163, `shiny/grid.R` line 70 |
| Formula | `spline(abs(corr), adaptive_nonlinear_regret_grid)` |
| Why separated | 它是解释文字中的 comparison，不是 soft-threshold estimate 本身 |
| What goes wrong if incorrect | 解释文字会误报 soft-threshold 和 nonlinear benchmark 的差距 |
| How to verify | `lookup_nonlinear_regret(result$variance_components$corr)` |

### `lookup_flci_critical_value()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `corr`, `B_FLCI` |
| Outputs | `c_value` |
| Plain-language computation | 从 `flci_adaptive_st_cv_grid` 选出 `B_FLCI + 1` 行，再按 signed `corr` 插值 |
| Shiny block replaced | `shiny/app.R` lines 182-187, `shiny/grid.R` lines 56-69 |
| Formula | `c = spline(corr)` on the selected FLCI row |
| Why separated | FLCI critical value 是独立 lookup |
| What goes wrong if incorrect | confidence interval 长度和 coverage 都会错 |
| How to verify | 默认输入 `B_FLCI=1` 下 `c_value` 应约为 `1.7676300` |

### `compute_flci_rejection_probabilities()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `corr`, `st`, `c_value`, optional `b_grid` |
| Outputs | `rej_prob` |
| Plain-language computation | 对每个 possible bias value 计算 FLCI 不覆盖真值的概率 |
| Shiny block replaced | `shiny/app.R` lines 189-201 |
| Formula | app 中 `pos`、`zero`、`neg` 三段积分 |
| Why separated | coverage 是数值积分，最容易出错，必须能单独审计 |
| What goes wrong if incorrect | best/worst coverage 会错 |
| How to verify | `rp <- compute_flci_rejection_probabilities(result$variance_components$corr, result$estimates$st, result$flci$c_value); range(rp$rej_prob)` |

### `compute_flci_coverage()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | rejection probabilities |
| Outputs | best and worst coverage |
| Plain-language computation | coverage = 1 - rejection probability；best 取最大 coverage，worst 取最小 coverage |
| Shiny block replaced | `shiny/app.R` lines 211-213 |
| Formula | `best = 1 - min(rej_prob)`, `worst = 1 - max(rej_prob)` |
| Why separated | table 需要显示 best/worst coverage |
| What goes wrong if incorrect | 会把 best 和 worst 反过来 |
| How to verify | 默认输入下 best 约 `0.9733`，worst 约 `0.8873` |

### `make_summary_table()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `inputs`, `variance`, `estimates`, `risk`, `flci`, `coverage` |
| Outputs | data frame |
| Plain-language computation | 把所有结果整理成 Shiny 网页表格格式 |
| Shiny block replaced | `shiny/app.R` lines 204-216 |
| Formula | 不是新公式，是 formatting |
| Why separated | 计算和展示分开，便于核对 |
| What goes wrong if incorrect | 数值可能对，但表格显示错 |
| How to verify | `result$summary_table` |

### `make_explanation_text()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | all intermediate lists |
| Outputs | named list of text |
| Plain-language computation | 生成 Shiny 页面中的解释段落 |
| Shiny block replaced | `shiny/app.R` lines 257-298 |
| Formula | 不是新公式，是 text assembly |
| Why separated | 初学者可以对照旧网页文字 |
| What goes wrong if incorrect | 解释会和数值不一致 |
| How to verify | `result$explanation$estimate_output` |

### `make_risk_curve_data()`

| Item | Explanation |
|---|---|
| Exported or internal | Exported |
| Inputs | `risk` |
| Outputs | data frame |
| Plain-language computation | 把 `b_grid`、`Y_U` risk、soft-threshold risk、oracle risk 放进表格 |
| Shiny block replaced | `shiny/app.R` lines 218-230 |
| Formula | `b_grid_scale = sign(b_grid) * sqrt(abs(b_grid))` |
| Why separated | Shiny 直接画图，package 返回数据更便于审计 |
| What goes wrong if incorrect | plot x-axis 或 y-series 会错 |
| How to verify | `head(result$risk_curve_data)` |

### `print.missadapt_soft_threshold()`

| Item | Explanation |
|---|---|
| Exported or internal | S3 method |
| Inputs | `result` object |
| Outputs | 控制台简短打印 |
| Plain-language computation | 显示 estimate、threshold、FLCI、coverage |
| Shiny block replaced | 对应网页 summary 的简短版本 |
| Formula | 不计算新公式 |
| Why separated | 让 `print(result)` 友好 |
| What goes wrong if incorrect | 不影响计算，只影响显示 |
| How to verify | `print(result)` |

### `summary.missadapt_soft_threshold()`

| Item | Explanation |
|---|---|
| Exported or internal | S3 method |
| Inputs | `result` object |
| Outputs | `summary_table` |
| Plain-language computation | 返回网页 summary table |
| Shiny block replaced | `shiny/app.R` lines 204-216 |
| Formula | 不计算新公式 |
| Why separated | 让 `summary(result)` 直接看表 |
| What goes wrong if incorrect | 不影响计算，只影响访问方式 |
| How to verify | `summary(result)` |

### `plot.missadapt_soft_threshold()`

| Item | Explanation |
|---|---|
| Exported or internal | S3 method |
| Inputs | `result` object |
| Outputs | base R plot |
| Plain-language computation | 用 `risk_curve_data` 画 `Y_U`、soft-threshold、oracle 三条曲线 |
| Shiny block replaced | `shiny/app.R` lines 232-255 |
| Formula | 不计算新公式，使用已计算 risk curve |
| Why separated | 不强制依赖 ggplot2，保持 package 轻量 |
| What goes wrong if incorrect | 图可能错，但 `risk_curve_data` 仍可直接检查 |
| How to verify | `plot(result)` |

## 8. Mathematical formula mapping

下表把 code variable、数学符号、含义、计算位置和使用位置对应起来。注意：这里解释的是 Shiny app 使用的计算形式，不是完整重写论文所有证明。

| Code variable | Mathematical notation | Meaning | Where it is computed | Used by which function |
|---|---|---|---|---|
| `YU` | `Y_U` | unrestricted estimate，稳健但可能不够精确 | user input | all main functions |
| `YR` | `Y_R` | restricted estimate，restriction 正确时更精确但可能有 bias | user input | diagnostics, GMM, estimate |
| `VU` | `sigma_U^2` | variance of `YU` | `compute_variance_components()` | GMM, corr, risk |
| `VR` | `sigma_R^2` | variance of `YR` | `compute_variance_components()` | `VO`, summary |
| `VUR` | `Cov(Y_U, Y_R)` | covariance between the two estimates | user input | `VO`, `VUO`, corr |
| `YO` | `Y_O = Y_R - Y_U` | estimated bias / over-identification difference | `compute_bias_diagnostics()` | `tO`, GMM, adaptive estimate |
| `VO` | `Var(Y_R - Y_U)` | variance of the difference | `compute_variance_components()` | `sigmaO`, `tO`, GMM |
| `sigmaO` | `sigma_O` | standard error of `Y_R - Y_U` | `compute_variance_components()` | `tO`, adaptive estimate, FLCI bias scale |
| `VUO` | `Cov(Y_U, Y_R - Y_U)` | covariance between unrestricted estimate and over-ID difference | `compute_variance_components()` | `corr`, GMM, adaptive estimate |
| `corr` | `rho` | correlation between `Y_U` and `Y_R - Y_U` | `compute_variance_components()` | threshold, risk, FLCI, regret |
| `tO` | `T_O = Y_O / sigma_O` | scaled over-ID statistic | `compute_bias_diagnostics()` and `compute_soft_threshold_estimate()` | soft-threshold rule, explanation text |
| `GMM` | efficient GMM estimate | efficient estimate if restriction is correct | `compute_gmm_estimator()` | adaptive estimate anchor |
| `V_GMM` | variance of GMM | variance of efficient estimate | `compute_gmm_estimator()` | output diagnostics |
| `st` | soft-threshold cutoff | cutoff selected by correlation | `lookup_soft_threshold()` | `soft_threshold_delta()`, risk, coverage |
| `delta` | soft-thresholded `T_O` | amount of scaled bias adjustment after thresholding | `soft_threshold_delta()` | adaptive estimate |
| `adaptive_st` | adaptive soft-threshold estimate | final adaptive point estimate | `compute_soft_threshold_estimate()` | summary table, FLCI |
| `b_grid` | grid over `b / sigma_O` | bias grid for risk and coverage | `shiny/grid.R`, loaded by package | risk, coverage, plot |
| `risk_function_st` | soft-threshold risk | normalized MSE curve for adaptive soft-threshold | `compute_risk_functions()` | max risk, plot |
| `risk_oracle` | oracle risk | risk benchmark if bias magnitude were known | `compute_risk_functions()` | max regret, plot |
| `regret_st` | adaptation regret | max ratio of soft-threshold risk to oracle risk minus 1 | `compute_risk_functions()` | summary table, explanation |
| `B_FLCI` | `B` | bound on `|b / sigma_O|` for FLCI critical value | user input | `lookup_flci_critical_value()` |
| `c` / `c_value` | FLCI critical value | multiplier on `sigmaU` for the interval | `lookup_flci_critical_value()` | FLCI lower/upper, coverage |
| `rej_prob` | rejection probability | probability interval misses the truth at each bias value | `compute_flci_rejection_probabilities()` | coverage |
| `best_coverage` | best coverage | highest coverage over bias grid | `compute_flci_coverage()` | summary table |
| `worst_coverage` | worst coverage | lowest coverage over bias grid | `compute_flci_coverage()` | summary table |

### Equation (1): joint normal approximation and covariance structure

直观意思：`YU` 和 `YR` 被看作两个带 sampling uncertainty 的估计量。它们有各自的 variance，也有 covariance。

代码对应：

```r
VU <- sigmaU^2
VR <- sigmaR^2
VO <- VR - 2 * VUR + VU
VUO <- VUR - VU
corr <- VUO / sqrt(VO) / sqrt(VU)
```

这一步不是 adaptive estimate 本身，而是把用户输入转成后面所有公式需要的 covariance structure。

### Equation (2): efficient GMM estimator under the restriction

直观意思：如果 restricted model 没有 bias，那么可以比 `YU` 更高效地组合信息。Shiny app 把这个 efficient estimate 写成：

```r
GMM <- YU - VUO / VO * YO
V_GMM <- VU - VUO / VO * VUO
```

`GMM` 是 adaptive estimator 的中心点。soft-thresholding 决定要不要、以及多大程度离开这个中心点。

### Equation (3): adaptation regret

直观意思：我们不知道 bias magnitude。如果有 oracle 知道 bias magnitude，它能达到更低 risk。adaptation regret 衡量当前 estimator 比 oracle 最坏情况下多付出多少 MSE。

代码对应：

```r
regret_st <- round(max(risk_function_st / risk_oracle), 2) - 1
```

如果 `regret_st = 0.45`，表格显示 `45%`，意思是最坏情况下 risk 比 oracle 高约 45%。

### Equation (4): estimator representation using a function of the over-identification statistic

直观意思：adaptive estimator 可以写成“GMM estimate 加上一个由 over-ID statistic 决定的 adjustment”。

代码对应：

```r
delta <- soft_threshold_delta(tO, st)
adaptive_st <- GMM + VUO / sigmaO * delta
```

`delta` 是 `tO` 经过 soft-thresholding 后剩下的部分。如果 `tO` 不超过 threshold，`delta = 0`，adaptive estimate 就保持在 `GMM`。

### Equations (5) and (6): B-minimax / oracle risk idea

直观意思：如果知道 bias bound `B`，可以做 B-minimax。如果不知道，就用 oracle risk 作为理论 benchmark。Shiny app 没有在 app 里重新求解 minimax problem，而是用 `shiny/grid.R` 里预先给出的 `rho_b_over_sigma` lookup table。

代码对应：

```r
risk_oracle <- corr^2 * rho_b_over_sigma + 1 - corr^2
```

这条 curve 是 risk plot 里的 `Oracle`。

### Section 4.3: soft-thresholding approximation

直观意思：fully nonlinear adaptive estimator 复杂，soft-thresholding 是一个简单近似。它像 LASSO 一样，把小的 over-ID statistic shrink 到 0，只对超过 threshold 的部分做调整。

代码对应：

```r
st <- lookup_soft_threshold(corr)$st
delta <- (tO > st) * (tO - st) + (tO < -st) * (tO + st)
adaptive_st <- GMM + VUO / sigmaO * delta
```

这就是本 package 的核心 estimator。

### Equation (8): FLCI / coverage critical value idea

直观意思：adaptive estimate 本身有 bias-variance trade-off，所以 interval 不能只是机械地复制 `YU +/- 1.96 sigmaU`。Shiny app 根据 `B_FLCI` 和 `corr` lookup 一个 critical value `c`，再用 numerical integration 检查 coverage。

代码对应：

```r
c_value <- lookup_flci_critical_value(corr, B_FLCI)$c_value
lower <- adaptive_st_display - c_value * sigmaU
upper <- adaptive_st_display + c_value * sigmaU
```

coverage 对应：

```r
rej_prob <- compute_flci_rejection_probabilities(corr, st, c_value)$rej_prob
best_coverage <- 1 - min(rej_prob)
worst_coverage <- 1 - max(rej_prob)
```

直观解释：`rej_prob` 是“不覆盖真值”的概率，所以 coverage 是 `1 - rej_prob`。

## 9. How to audit numerically

建议按下面顺序检查。每一步都对应一个 Shiny block。

```r
library(MissAdapt)

inputs <- check_missadapt_inputs(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)

variance <- compute_variance_components(inputs$sigmaU, inputs$sigmaR, inputs$VUR)
diagnostics <- compute_bias_diagnostics(
  inputs$YU, inputs$YR, inputs$sigmaU, inputs$sigmaR, variance, inputs$digits
)
threshold <- lookup_soft_threshold(variance$corr)
gmm <- compute_gmm_estimator(inputs$YU, diagnostics$YO, variance)
est <- compute_soft_threshold_estimate(
  inputs$YU, diagnostics$YO, variance, threshold$st, gmm$GMM, inputs$digits
)
risk <- compute_risk_functions(variance$corr, est$st)
flci_cv <- lookup_flci_critical_value(variance$corr, inputs$B_FLCI)
rej <- compute_flci_rejection_probabilities(variance$corr, est$st, flci_cv$c_value)
cov <- compute_flci_coverage(rej)

est$adaptive_st
risk$regret_st
flci_cv$c_value
cov$worst_coverage
```

默认输入下，关键检查值约为：

| Quantity | Expected value |
|---|---:|
| `st` | `0.6401900` |
| `tO` | `-1.5852582` |
| raw `adaptive_st` | `0.3613473` |
| displayed `adaptive_st` | `0.36` |
| `regret_st` | `0.45` |
| `risk_st` | `0.24` |
| `c_value` for `B_FLCI = 1` | `1.7676300` |
| `best_coverage` | about `0.9733` |
| `worst_coverage` | about `0.8873` |

这些值也写进了 `tests/test-missadapt.R`。

## 10. What was deliberately not done

1. 没有使用 Zenodo replication package。
2. 没有替换 `shiny/grid.R` 的 lookup table。
3. 没有把 `README.md` 里的 broader R functions 当作 shortcut。
4. 没有从不存在的旧 `R/` 文件夹静默调用函数。本 workspace 开始时没有 usable `R/` package code；本次创建的 `R/missadapt-soft-threshold.R` 是从 Shiny app 拆出来的。
5. 没有重写论文全部 estimator，只实现 Shiny app 当前展示的 adaptive soft-threshold calculator。

如果以后想用 Zenodo 或论文 replication package 做 validation，可以作为外部验证材料另开一步，但不应混入本 implementation，除非导师明确批准。
