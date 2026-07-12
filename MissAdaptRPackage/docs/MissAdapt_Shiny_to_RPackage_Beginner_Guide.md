# MissAdapt 从 Shiny App 到 R Package：零基础中文学习手册

> **读者定位**：本手册写给刚开始接触 R、R package、Shiny、计量经济 adaptive estimator，以及 Armstrong-Kline-Sun / Sun 论文的读者。  
> **任务边界**：本手册只解释当前 repository 中已经完成的 Shiny-to-R-package 转换，不修改 estimator implementation。  
> **source of truth**：`shiny/app.R`、`shiny/grid.R`、`R/missadapt-soft-threshold.R`、`DESCRIPTION`、`NAMESPACE`、`tests/`、`docs/`，以及 Armstrong, Kline, and Sun 的 “Adapting to Misspecification” 论文。  
> **不用作 source of truth**：Zenodo、Matlab `.mat` 文件、外部 replication package code。

## 手动目录

1. Executive summary for a beginner  
2. Big-picture economic intuition  
3. Full workflow overview  
4. File map  
5. Beginner R language mini-course  
6. Paper roadmap  
7. Formula-by-formula explanation  
8. Shiny app to R package mapping  
9. Subfunction-by-subfunction full explanation  
   9.1 Three-way comparison: paper, Shiny app, R package  
   9A. Per-function subsections for audit  
10. Default numerical walkthrough  
11. How to run the package locally  
12. How to verify correctness  
13. Common beginner confusions  
14. Implementation story: how the Shiny app became R code  
15. Final study plan  
16. Word document formatting notes  
17. Final notes and assumptions

---

# 1. Executive summary for a beginner

这个项目做的是一件非常具体的事：把一个网页形式的 Shiny calculator，转换成可以在 R 里反复调用、检查、测试的 R package 函数。它不是重写整篇论文，也不是发明新的 estimator。它只是把原来藏在 Shiny server 里的计算步骤拆出来，让每一步都能在 R console 里看见。

原始 Shiny app 的工作方式是：

```text
网页输入数字 → 点击 Adapt → 网页显示 estimate, table, explanation, plot
```

转换后的 R package 工作方式是：

```text
R 里调用 missadapt_soft_threshold() → 返回 result 对象 → result 里包含 table, explanation, risk data, FLCI, coverage
```

你可以这样运行默认例子：

```r
result <- missadapt_soft_threshold()
result$summary_table
result$explanation
head(result$risk_curve_data)
```

论文要解决的问题是：研究者经常有两个估计量。一个估计量更稳健但更吵，另一个估计量更精确但依赖更强的 restriction。如果 restriction 正确，精确的估计量很好；如果 restriction 错了，它可能有 bias。Adaptive estimator 的目标是在 robustness 和 efficiency 之间做一个有原则的折中。

本 package 的主 estimator 是 **adaptive soft-threshold estimator**。它来自 Shiny app 当前实现的计算逻辑。论文中还讨论 fully nonlinear adaptive estimator，但当前 Shiny app 没有把 fully nonlinear estimator 作为最终 point estimate 输出。当前 package 也没有静默引入 fully nonlinear point estimator。

**Beginner note**：第一次阅读时，建议先关注三件事：`YU` 和 `YR` 是什么、`tO = (YR - YU) / std(YR - YU)` 是什么、soft-thresholding 为什么会把最终 estimate 放在 `GMM` 和更稳健方向之间。

---

# 2. Big-picture economic intuition

## 2.1 `YU` 是什么？

`YU` 是 unrestricted estimator。你可以把它理解成“更谨慎但更吵”的估计量。它不强行相信 restricted model，因此在 restriction 可能错的时候更 robust。缺点是它通常使用了更少的结构性假设，所以 standard error 可能更大。

默认 Shiny 例子中：

```r
YU = 0.43
sigmaU = 0.14
```

## 2.2 `YR` 是什么？

`YR` 是 restricted estimator。它像一个更“锋利”的工具：如果 restriction 正确，它通常更精确，standard error 更小；但如果 restriction 错了，它可能有 bias。

默认例子中：

```r
YR = 0.26
sigmaR = 0.09
```

它比 `YU` 更精确，因为 `0.09 < 0.14`。但 `YR` 和 `YU` 的差距 `YR - YU = -0.17` 暗示 restriction 可能不是完全无害。

## 2.3 为什么不直接做 pre-test？

一个简单想法是：先测试 `YR` 和 `YU` 是否显著不同。如果不同，用 `YU`；如果不不同，用 `YR`。这就是 pre-test 风格。

问题是 pre-test 会突然切换。小小超过 threshold，就完全用一个 estimator；小小没有超过 threshold，就完全用另一个 estimator。在中等 bias 区域，pre-test 可能既没有稳健性，也没有理想 precision。论文和 Shiny app 都强调：adaptive 的目标不是粗暴二选一，而是更平滑地调整。

## 2.4 Robustness-efficiency tradeoff

- Robustness：即使 restriction 错了，也不太容易被误导。
- Efficiency：如果 restriction 对了，估计更精确，variance 更小。

`YU` 偏 robustness；`YR` 偏 efficiency。Adaptive estimator 试图根据数据里显示的 restriction credibility，在两者之间做平衡。

## 2.5 Oracle 和 adaptation regret

Oracle 是一个理论参照对象。它不是现实中的研究者，而是假设有一个“知道 bias bound 的理想观察者”。如果 oracle 知道 bias 的大小范围，就可以选择最好的 risk tradeoff。

Adaptation regret 衡量：当前 estimator 最坏情况下比 oracle benchmark 差多少。简单说：

```text
adaptation regret = 当前 estimator 的最坏 risk / oracle risk - 1
```

如果 regret 是 `45%`，意思是最坏情况下 risk 比 oracle 高约 45%。这不是 p-value，也不是 bias 本身，而是 performance relative to oracle。

**Intuition box**：`YU` 像谨慎但噪声大的估计；`YR` 像精确但依赖假设的估计；adaptive estimator 像一个审慎的中间方案，它看 `YR` 和 `YU` 差多少，再决定离 efficient restricted direction 多远。

---

# 3. Full workflow overview

下面是转换成 R package 后的完整 pipeline。

## A. Main estimator calculation

1. 用户调用：

```r
result <- missadapt_soft_threshold()
```

2. 函数接收输入：`YU`、`sigmaU`、`YR`、`sigmaR`、`VUR`、`B_FLCI`。
3. `check_missadapt_inputs()` 检查输入是否有效。
4. `compute_variance_components()` 计算 `VU`、`VR`、`VO`、`sigmaO`、`VUO`、`corr`。
5. `compute_bias_diagnostics()` 计算 `YO = YR - YU` 和 `tO = YO / sigmaO`。
6. `lookup_soft_threshold()` 用 `corr` 和 `grid.R` lookup table 找到 `st`。
7. `compute_gmm_estimator()` 计算 restriction 正确时的 efficient GMM estimate。
8. `soft_threshold_delta()` 计算 soft-threshold delta。
9. `compute_soft_threshold_estimate()` 计算主 estimator：adaptive soft-threshold estimate。

## B. Performance evaluation and explanation

10. `compute_risk_functions()` 计算 risk、oracle risk、max risk、max regret。
11. `lookup_nonlinear_regret()` 只查 fully nonlinear adaptive estimator 的 regret benchmark，用于比较；它不计算 fully nonlinear point estimate。
12. `lookup_flci_critical_value()` 查 FLCI critical value。
13. `compute_flci_rejection_probabilities()` 通过 numerical integration 计算 rejection probabilities。
14. `compute_flci_coverage()` 把 rejection probabilities 转成 best/worst coverage。
15. `make_summary_table()` 创建 Shiny-equivalent summary table。
16. `make_explanation_text()` 创建 Shiny-equivalent explanation text。
17. `make_risk_curve_data()` 创建 plot data。
18. 主函数返回结构化的 `result` object。

**Check yourself**：估计本身主要在步骤 1-9 完成；步骤 10-17 是评估、解释、展示和画图数据。

---

# 4. File map

| File path | New/modified/original | What it contains | Why it matters | Should a beginner edit it? |
|---|---|---|---|---|
| `shiny/app.R` | Original source snapshot | 旧 Shiny web app，包括 UI 和 server calculation | 这是 Shiny 计算逻辑的主 source of truth | 不建议编辑；先读懂 |
| `shiny/grid.R` | Original source snapshot | soft-threshold、oracle risk、FLCI、nonlinear regret benchmark 的 lookup values | 所有 lookup 都来自这里 | 不建议编辑；改了会改结果 |
| `R/missadapt-soft-threshold.R` | Converted package code | 从 Shiny server 拆出来的普通 R functions | package 的核心代码 | 初学者先阅读，不要轻易改 |
| `inst/extdata/shiny-grid.R` | Package-internal copy | `shiny/grid.R` 的内部副本 | 安装 package 后仍能找到 lookup table | 不建议编辑；应与 `shiny/grid.R` 保持一致 |
| `DESCRIPTION` | Package metadata | 包名、版本、依赖、说明、license 指向 | R 用它识别 package | 一般不改 |
| `NAMESPACE` | Package export map | 哪些函数对用户可见，以及导入哪些 base functions | 决定 `MissAdapt::function()` 是否可用 | 一般不改 |
| `man/` | Help files | `.Rd` 帮助文档 | 让 `?missadapt_soft_threshold` 能工作 | 一般不改；通常由 roxygen2 生成 |
| `tests/test-missadapt.R` | Base R tests | 不依赖额外包的自动检查 | 验证默认例子的关键数值 | 可读，不建议乱改 |
| `tests/testthat/` | Optional testthat tests | 更标准的 testthat 风格 equivalence check | 安装 testthat 后可运行 | 可读 |
| `docs/beginner_guide_zh.md` | Earlier guide | 初版中文审计说明 | 有助于快速理解项目 | 可作为补充阅读 |
| `docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md` | New guide source | 本 Word 手册的 Markdown 版本 | 便于版本管理和全文搜索 | 可补充学习笔记 |
| `docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.docx` | New Word guide | 本手册的 Word 版本 | 便于离线阅读、打印、批注 | 可以阅读批注，不建议当源文件改公式 |
| `README.md` | Original/context | upstream project background | 提供背景，不作为替代 implementation | 一般不改 |

**Common mistake**：不要把 `README.md` 里的 broader R functions 当成当前 Shiny conversion 的 source of truth。本任务的 implementation trace 主要来自 `shiny/app.R` 和 `shiny/grid.R`。

---

# 5. Beginner R language mini-course

## 5.1 Assignment

```r
VU <- sigmaU^2
```

`<-` 的意思是“把右边的结果存进左边的名字”。如果 `sigmaU = 0.14`，那么 `sigmaU^2 = 0.0196`，所以 `VU` 现在保存 `0.0196`。

## 5.2 Functions

```r
compute_variance_components <- function(sigmaU, sigmaR, VUR) {
  ...
}
```

`function(...)` 定义一个可重复使用的计算。括号里的 `sigmaU`、`sigmaR`、`VUR` 是输入。大括号里面是计算过程。函数最后返回的 object 是输出。

## 5.3 Named arguments

```r
missadapt_soft_threshold(YU = 0.43, sigmaU = 0.14)
```

这里 `YU = 0.43` 的意思是：把 `0.43` 传给函数里名叫 `YU` 的参数。named arguments 让代码更清楚，也避免顺序记错。

## 5.4 Lists

```r
list(VU = VU, VR = VR, VO = VO)
```

list 像一个有标签的盒子。它可以同时装多个值。比如 `compute_variance_components()` 返回一个 list，里面有 `VU`、`VR`、`VO`、`sigmaO`、`VUO`、`corr`。

## 5.5 `$`

```r
result$variance_components$corr
```

`$` 的意思是“进入这个盒子，取出某个名字”。这句表示：先进入 `result`，再进入里面的 `variance_components`，再取出 `corr`。

## 5.6 `if`, `else`, and `stop()`

```r
if (sigmaU <= 0 || sigmaR <= 0) {
  stop("sigmaU and sigmaR must both be positive.")
}
```

`if` 是条件判断。如果 standard error 不为正，后面的 variance 和 square root 都会失去意义，所以函数用 `stop()` 立刻报错。`stop()` 不是估计公式，它是安全检查。

## 5.7 TRUE/FALSE as 1/0

Shiny app 里有这一句：

```r
(tO > st) * (tO - st) + (tO < -st) * (tO + st)
```

在 R 的算术里，`TRUE` 会当成 `1`，`FALSE` 会当成 `0`。所以：如果 `tO > st`，第一项打开；如果 `tO < -st`，第二项打开；如果 `-st <= tO <= st`，两项都是 0。

## 5.8 Vectors and grids

`b_grid`、`st_thresholds_grid` 都是 vector，也就是一串数字。risk/coverage 计算不是只在一个 bias value 上做，而是在很多 bias grid points 上做。这样才能看最坏情况下 risk 或 coverage。

## 5.9 `splinefun()`

lookup table 只在有限 grid points 上给出数值。但真实输入的 `corr` 不一定正好落在 grid point 上。`splinefun()` 用已有 table 做平滑插值，估算中间位置的值。

```r
st_function <- splinefun(Sigma_UO_grid, st_thresholds_grid, method = "fmm")
st <- st_function(abs(corr))
```

## 5.10 `pnorm()` and `dnorm()`

`pnorm()` 是 standard normal CDF，表示正态分布左侧概率。`dnorm()` 是 standard normal PDF，表示正态密度。risk 和 coverage 公式里需要正态概率与密度，所以会用到它们。

## 5.11 `integrate()`

`integrate()` 做 numerical integration。FLCI coverage 不是一个简单闭式数字，所以 app 对每个 `b_grid` value，把 positive、zero、negative 三个区域的概率积分加起来。

## 5.12 `system.file()` and `sys.source()`

Shiny app 可以写 `source("grid.R")`，因为 app 通常从 `shiny/` 文件夹启动。R package 不应该这样做，因为用户可能从任何 working directory 调用函数。package 改用：

```r
grid_path <- system.file("extdata", "shiny-grid.R", package = "MissAdapt")
sys.source(grid_path, envir = env)
```

## 5.13 S3 methods

R 里 object 可以有 class。这个 package 返回的 object class 是 `"missadapt_soft_threshold"`，所以 R 看到 `print(result)`、`summary(result)`、`plot(result)` 时，会自动使用对应的 `print.missadapt_soft_threshold()`、`summary.missadapt_soft_threshold()`、`plot.missadapt_soft_threshold()`。



---

# 6. Paper roadmap

下表用 equation number 作为稳定引用。PDF page number 会随 arXiv、journal、打印设置而变化，所以本手册不伪造精确页码；如果不能稳定确认页码，就写 “around Section ... / near Equation ...”。

| Paper page / section | Formula | Main idea | Code variables | Shiny app block | R package function |
|---|---|---|---|---|---|
| Introduction / motivation | no single formula | robustness-efficiency tradeoff; adaptive estimation; oracle comparison | `YU`, `YR`, risk, regret | app title/explanation text | `make_explanation_text()` |
| Introductory example | default numbers | example inputs: `YU=0.43`, `sigmaU=0.14`, `YR=0.26`, `sigmaR=0.09` | same names | UI defaults lines 25-35 | default arguments of `missadapt_soft_threshold()` |
| Around Equation (1) | joint normal setup | describe sampling distribution and covariance between `Y_U` and `Y_O` | `VU`, `VO`, `sigmaO`, `corr`, `YO` | lines 135-147 | `compute_variance_components()`, `compute_bias_diagnostics()` |
| Around Equation (2) | efficient GMM | efficient estimator under correct restriction | `GMM`, `V_GMM`, `VUO`, `VO` | line 148 | `compute_gmm_estimator()` |
| Around Equation (3) | adaptation regret | compare estimator risk to oracle risk | `risk_function_st`, `risk_oracle`, `regret_st` | lines 154-163 | `compute_risk_functions()` |
| Around Equation (4) | estimator representation | estimator is GMM plus function of `T_O` | `tO`, `delta`, `adaptive_st` | line 149 | `soft_threshold_delta()`, `compute_soft_threshold_estimate()` |
| Around Equations (5)-(6) | B-minimax/oracle | oracle and lookup-table idea | `rho_b_over_sigma`, `b_grid` | `grid.R` lookup | `compute_risk_functions()` |
| Section 4.3 | soft-thresholding | simple approximation to nonlinear adaptive rule | `st`, `delta` | lines 141-149 | `lookup_soft_threshold()`, `soft_threshold_delta()` |
| Around Equation (8) | FLCI | fixed-length interval critical value and coverage | `B_FLCI`, `c_value`, `rej_prob` | lines 182-201 | `lookup_flci_critical_value()`, `compute_flci_rejection_probabilities()` |
| Introductory tables | result table | app/package table mirrors example output | `summary_table` | lines 204-216 | `make_summary_table()` |

**Important distinction**：论文里的 fully nonlinear adaptive estimator 是理论上更 general 的 object；Shiny app 当前最终 point estimate 是 soft-threshold adaptive estimator。package 保持这个选择。

---

# 7. Formula-by-formula explanation

## 7.1 Equation (1): joint normal setup

**Paper location**：around Equation (1)。  
**Formula idea**：`Y_U` 和 `Y_O = Y_R - Y_U` 被看作 joint normal approximation 下的随机估计量。

Plain English：我们有一个稳健估计 `YU`，还有一个差值 `YO = YR - YU`。这个差值告诉我们 restricted estimate 和 unrestricted estimate 有多不一致。因为它们都是估计量，所以都有 sampling uncertainty。

Code mapping：

```r
VU <- sigmaU^2
VR <- sigmaR^2
VO <- VR - 2 * VUR + VU
sigmaO <- sqrt(VO)
VUO <- VUR - VU
corr <- VUO / sqrt(VO) / sqrt(VU)
YO <- YR - YU
tO <- YO / sqrt(VO)
```

Package functions：`compute_variance_components()` and `compute_bias_diagnostics()`。

Default example：`YO=-0.17`，`VO=0.0115`，`sigmaO≈0.1072`，`corr≈-0.766`，`tO≈-1.585`。

Common misunderstanding：`YO` 不是最终 treatment effect。它是两个 estimates 的差，用来判断 restriction 可能带来的 bias signal。

## 7.2 Equation (2): efficient GMM

**Paper location**：around Equation (2)。  
**Formula**：

```text
GMM = Y_U - (VUO / VO) * Y_O
```

论文记号也可以写成：

```text
Y_{R,GMM} = Y_U - (rho * sigma_U / sigma_O) * Y_O
```

因为 `rho = VUO / (sigmaO * sigmaU)`，所以 `rho * sigmaU / sigmaO = VUO / sigmaO^2 = VUO / VO`。

Shiny code：

```r
GMM <- YU - VUO / VO * YO
V_GMM <- VU - VUO / VO * VUO
```

Package function：`compute_gmm_estimator()`。默认例子中 `GMM≈0.26`。

Common misunderstanding：GMM 不是 adaptive final estimate。它是 soft-threshold adjustment 的 anchor。

## 7.3 Equation (3): adaptation regret

Adaptation regret 是当前 estimator 和 oracle benchmark 的最坏相对差距。

Shiny code：

```r
risk_function_st <- corr^2 * Eb(st) + 1 - corr^2
risk_oracle <- corr^2 * rho_b_over_sigma + 1 - corr^2
regret_st <- round(max(risk_function_st / risk_oracle), 2) - 1
```

Package function：`compute_risk_functions()`。

- `risk_function_st`：soft-threshold estimator 的 normalized risk curve。
- `risk_oracle`：oracle risk curve。
- `risk_st`：soft-threshold estimator 的 maximum risk minus 1。
- `regret_st`：相对 oracle 的 maximum regret。

Max risk 和 max regret 不一样：max risk 只看自己的 worst-case risk；max regret 看自己相对于 oracle 差多少。默认例子中 `regret_st = 0.45`，表格显示 `45%`。

## 7.4 Equation (4): estimator representation

Estimator 可以写成 GMM 加上一个由 `T_O` 决定的 correction。

```r
adaptive_st <- VUO / sqrt(VO) * delta + GMM
```

其中：

```r
delta <- soft_threshold_delta(tO, st)
```

Package functions：`soft_threshold_delta()` and `compute_soft_threshold_estimate()`。

Default example：`tO≈-1.585`，`st≈0.640`，`delta=tO+st≈-0.945`，`adaptive_st≈0.361`，displayed estimate 是 `0.36`。

## 7.5 Equations (5) and (6): oracle and lookup table idea

Fully optimal adaptive estimator 通常不是一个简单闭式公式。论文通过数值方法得到相关对象；Shiny app 使用预计算 lookup tables，这样用户不需要每次重新求解 minimax problem。

| Object in `grid.R` | Meaning |
|---|---|
| `st_thresholds_grid` | soft-threshold cutoff lookup |
| `rho_b_over_sigma` | oracle risk lookup component |
| `adaptive_nonlinear_regret_grid` | fully nonlinear adaptive estimator regret benchmark |
| `flci_adaptive_st_cv_grid` | FLCI critical values for soft-threshold estimator |

Package functions：`missadapt_lookup_tables()`、`lookup_soft_threshold()`、`lookup_nonlinear_regret()`、`lookup_flci_critical_value()`。

Lookup tables 是把复杂数值解预先算好后保存起来。只要 source 是 `shiny/grid.R`，package 就是在复现 Shiny app 的逻辑。

## 7.6 Section 4.3: soft-thresholding

Soft-threshold formula：

```text
如果 T > lambda:        delta_lambda(T) = T - lambda
如果 |T| <= lambda:     delta_lambda(T) = 0
如果 T < -lambda:       delta_lambda(T) = T + lambda
```

Shiny code：

```r
(tO > st) * (tO - st) + (tO < -st) * (tO + st)
```

Package function：`soft_threshold_delta()`。

Pre-test 是突然切换；soft-thresholding 是平滑地保留超过 threshold 的部分。小差距不反应过度，大差距逐渐调整。

## 7.7 Equation (8): FLCI

FLCI means fixed-length confidence interval。Shiny app 用 `B_FLCI` 表示 bias upper bound，单位是 `std(YR - YU)`。它根据 `corr` 和 `B_FLCI` lookup critical value：

```r
flci_st_c_function <- splinefun(...)
c <- flci_st_c_function(corr)
```

然后 interval centered at adaptive soft-threshold estimate：

```text
adaptive_st +/- c_value * sigmaU
```

Coverage integration：

```r
for (j in 1:Kb) {
  rej_prob[j] <- integrate(pos, ...) + integrate(zero, ...) + integrate(neg, ...)
}
```

Package functions：`lookup_flci_critical_value()`、`compute_flci_rejection_probabilities()`、`compute_flci_coverage()`。

Best coverage 是所有 bias grid 上最高的 coverage；worst coverage 是最低的 coverage。它不一定正好等于 95%，因为 adaptive interval 中心会随数据变，coverage 在不同 bias 情况下不同。

---

# 8. Shiny app to R package mapping

| Shiny app block | Original Shiny purpose | New package function | Why it was split | Output |
|---|---|---|---|---|
| `numericInput("YU")`, `numericInput("sigmaU")`, `numericInput("YR")`, `numericInput("sigmaR")`, `numericInput("VUR")`, `sliderInput("slider")` | 网页收集输入 | arguments of `missadapt_soft_threshold()` | 让用户在 R 里传入数值 | `inputs` |
| `source("grid.R")` | 载入 lookup tables | `missadapt_lookup_tables()` + `inst/extdata/shiny-grid.R` | package 不依赖 working directory | lookup list |
| variance block | 算 `VU`, `VR`, `VO`, `VUO`, `corr` | `compute_variance_components()` | 所有后续公式都依赖 | variance list |
| bias and over-ID block | 算 `YO`, `tO` | `compute_bias_diagnostics()` | 诊断和 estimator 都要用 | diagnostics list |
| threshold interpolation | 根据 `corr` 找 `st` | `lookup_soft_threshold()` | lookup table 独立审计 | `st` |
| GMM calculation | 算 efficient estimate | `compute_gmm_estimator()` | GMM 是 anchor | `GMM`, `V_GMM` |
| adaptive soft-threshold formula | 算 final point estimate | `soft_threshold_delta()`, `compute_soft_threshold_estimate()` | 把 delta 和 estimate 分开 | `adaptive_st` |
| risk calculation | 算 risk 和 oracle risk | `compute_soft_threshold_risk_Eb()`, `compute_risk_functions()` | risk formula 较复杂 | risk list |
| nonlinear regret benchmark | 查 fully nonlinear regret | `lookup_nonlinear_regret()` | 只用于比较解释 | benchmark regret |
| FLCI critical value lookup | 查 `c` | `lookup_flci_critical_value()` | interval width 单独审计 | `c_value` |
| coverage integration | 算 `rej_prob` 和 coverage | `compute_flci_rejection_probabilities()`, `compute_flci_coverage()` | integration 易出错，必须拆开 | coverage list |
| `renderTable()` | 网页表格 | `make_summary_table()`, `result$summary_table` | package 返回 data frame | table |
| `renderText()` | 网页解释文字 | `make_explanation_text()`, `result$explanation` | package 返回 text list | explanation |
| `renderPlot()` | 网页图 | `make_risk_curve_data()`, `plot.missadapt_soft_threshold()` | 数据和画图分开 | plot data |

---

# 9. Subfunction-by-subfunction full explanation

下表覆盖 `R/missadapt-soft-threshold.R` 中的每个函数。`lookup_nonlinear_regret()` 的说明会特别强调：它只查 benchmark，不改变主估计量。

| Function | Exported/internal | Inputs | Outputs | Plain-English explanation | Formula connection | Shiny block replaced | R concepts | What could go wrong | How to inspect/test |
|---|---|---|---|---|---|---|---|---|---|
| `missadapt_lookup_tables()` | internal | none | lookup list | 读取并缓存 package 内部的 `shiny-grid.R` | lookup support | `source("grid.R")` | `local`, cache, `system.file`, `sys.source` | 所有 lookup 结果错 | `MissAdapt:::missadapt_lookup_tables()` |
| `is_scalar_number()` | internal | any object | TRUE/FALSE | 检查是否为长度 1 的有限数字 | input validation | numeric input safety | `is.numeric`, `length`, `is.finite` | 无效输入进入公式 | `MissAdapt:::is_scalar_number(0.43)` |
| `infer_shiny_digits()` | internal | `YU` | digits | 模仿 Shiny 的 rounding rule | display only | line 150 | `round`, `which` | table 小数位不一致 | 默认应为 2 |
| `format_interval()` | internal | lower, upper, digits | string | 格式化 interval | display only | table paste | `paste0`, `round` | interval 显示错 | internal call |
| `format_percent_shiny()` | internal | number | percent string | Shiny 风格百分比 | display only | percentage display | `format`, `round` | 百分比显示错 | internal call |
| `format_percent_from_rounded()` | internal | rounded number | percent string | 把 `0.45` 写成 `45%` | display only | table display | string formatting | table 显示错 | internal call |
| `check_missadapt_inputs()` | exported | user inputs | checked input list | 检查输入是否合法 | safety | inputs/slider | lists, `if`, `stop` | invalid input breaks math | run with defaults |
| `compute_variance_components()` | exported | `sigmaU`, `sigmaR`, `VUR` | `VU`, `VR`, `VO`, `sigmaO`, `VUO`, `corr` | 计算 variance/correlation pieces | Equation (1) | lines 135-139 | arithmetic, list | all downstream wrong | `corr≈-0.766` |
| `compute_bias_diagnostics()` | exported | estimates, variance | `YO`, `tO`, warnings | 计算 bias proxy and over-ID statistic | Equation (1) | lines 93-125, 146-147 | `$`, warnings | wrong bias direction | `YO=-0.17` |
| `lookup_soft_threshold()` | exported | `corr` | `st` | lookup soft threshold | Section 4.3 | lines 141-144 | `splinefun` | estimate/risk wrong | `st≈0.640` |
| `soft_threshold_delta()` | exported | `tO`, `st` | `delta` | 保留超过 threshold 的部分 | Section 4.3 | line 149 | TRUE/FALSE arithmetic | adjustment wrong | `delta≈-0.945` |
| `compute_gmm_estimator()` | exported | `YU`, `YO`, variance | `GMM`, `V_GMM`, `se_GMM` | restriction 正确时的 efficient estimate | Equation (2) | line 148 | arithmetic | anchor wrong | `GMM≈0.26` |
| `compute_soft_threshold_estimate()` | exported | `YU`, `YO`, variance, `st`, `GMM` | `adaptive_st` and display versions | 计算主 point estimate | Equation (4), Section 4.3 | lines 146-153 | helper calls | final estimate wrong | `adaptive_st≈0.361` |
| `compute_soft_threshold_risk_Eb()` | exported | `l`, `b_grid` | risk component vector | 计算 Eb risk component | risk formula | line 155 | vectors, `pnorm`, `dnorm` | risk/regret wrong | `head(...)` |
| `compute_risk_functions()` | exported | `corr`, `st` | risk and regret list | 计算 risk curve, oracle, max regret | Equation (3), (5)-(6) | lines 154-163 | vectors, `max` | table/plot wrong | `regret_st=0.45` |
| `lookup_nonlinear_regret()` | exported | `corr` | benchmark regret | 只查 fully nonlinear regret benchmark | comparison benchmark | lines 162-163 | `splinefun` | explanation benchmark wrong | compare explanation text |
| `lookup_flci_critical_value()` | exported | `corr`, `B_FLCI` | `c_value` | 查 FLCI multiplier | Equation (8) | lines 182-187 | matrix row, `splinefun` | interval width wrong | `c≈1.768` |
| `compute_flci_rejection_probabilities()` | exported | `corr`, `st`, `c_value` | `rej_prob` | 数值积分计算不覆盖概率 | Equation (8) | lines 189-201 | loop, `integrate` | coverage wrong | range of probabilities |
| `compute_flci_coverage()` | exported | rejection probabilities | best/worst coverage | `coverage = 1 - rejection` | coverage | lines 211-213 | `min`, `max` | best/worst reversed | best≈0.973, worst≈0.887 |
| `make_summary_table()` | exported | intermediate lists | data frame | 生成 Shiny table | display | `renderTable` | `data.frame` | display wrong | `result$summary_table` |
| `make_explanation_text()` | exported | intermediate lists | text list | 生成 Shiny text | explanation | `renderText` | `paste`, branch | explanation mismatch | `result$explanation` |
| `make_risk_curve_data()` | exported | risk list | data frame | 生成 plot data | risk plot | plot data block | data frame | plot wrong | `head(result$risk_curve_data)` |
| `missadapt_soft_threshold()` | exported | user arguments | result object | 串起完整 pipeline | all main formulas | `observeEvent` | function orchestration | output object wrong | run default example |
| `print.missadapt_soft_threshold()` | S3 method | result | console text | 友好打印 | no new formula | concise table replacement | S3 | print wrong | `print(result)` |
| `summary.missadapt_soft_threshold()` | S3 method | result | summary table | 返回 table | no new formula | `renderTable` | S3 | summary wrong | `summary(result)` |
| `plot.missadapt_soft_threshold()` | S3 method | result | base R plot | 画 risk curves | risk plot | `renderPlot` | S3, graphics | plot wrong | `plot(result)` |

## 9.1 Three-way comparison: paper, Shiny app, R package

| Concept | Paper | Shiny app | R package |
|---|---|---|---|
| Fully nonlinear adaptive estimator | Discussed as optimal/near-optimal adaptive object | Not implemented as final point estimate in current app | Not implemented as final point estimate |
| Soft-threshold adaptive estimator | Discussed as simple approximation | Main reported point estimate | Main reported point estimate `adaptive_st` |
| Nonlinear regret benchmark | Benchmark for comparison | Looked up via `adaptive_nonlinear_regret_grid` | `lookup_nonlinear_regret()` only |
| Final reported point estimate | Depends on estimator chosen | Soft-threshold estimate | `result$estimates$adaptive_st` |
| Risk curve | Used to compare estimators | plots `Y_U`, soft-threshold, oracle | `result$risk_curve_data`, `plot(result)` |
| FLCI | Fixed-length CI idea | Soft-threshold FLCI lookup and coverage | `result$flci`, `result$coverage` |

**Repeat this point**：`lookup_nonlinear_regret()` does not affect `adaptive_st`, FLCI, coverage, or risk plot data. It only provides a comparison sentence in the explanation text.




## 9A. Per-function subsections for audit

### 9A.1 `missadapt_lookup_tables()`

- Function name：`missadapt_lookup_tables()`。
- Exported or internal：internal。
- Inputs：none。
- Outputs：lookup list containing `st_thresholds_grid`, `b_grid`, `rho_b_over_sigma`, `flci_adaptive_st_cv_grid`, `adaptive_nonlinear_regret_grid`, and correlation grids。
- Plain-English explanation：把 Shiny app 原来 `source("grid.R")` 的行为改成 package-safe loading。
- Mathematical formula connection：支持 threshold lookup、oracle risk、nonlinear regret benchmark、FLCI critical value。
- Shiny app block replaced：`source("grid.R")`。
- R language concepts used：closure, cache, `system.file()`, `sys.source()`, environment。
- What could go wrong：如果它读错文件，所有 lookup-based results 都会错。
- How to inspect/test：`MissAdapt:::missadapt_lookup_tables()`。

### 9A.2 `is_scalar_number()`

- Function name：`is_scalar_number()`。
- Exported or internal：internal。
- Inputs：one R object。
- Outputs：TRUE/FALSE。
- Plain-English explanation：确认输入是一个有限数字，而不是 vector、text、NA 或 Inf。
- Mathematical formula connection：无；这是公式前的安全门。
- Shiny app block replaced：Shiny numeric input 的基本限制。
- R language concepts used：`is.numeric()`, `length()`, `is.finite()`。
- What could go wrong：坏输入可能进入平方根、插值或积分。
- How to inspect/test：`MissAdapt:::is_scalar_number(0.43)` 应为 TRUE。

### 9A.3 `infer_shiny_digits()`

- Function name：`infer_shiny_digits()`。
- Exported or internal：internal。
- Inputs：`YU`。
- Outputs：integer display digits。
- Plain-English explanation：模仿 Shiny app 根据 `YU` 推断显示小数位数。
- Mathematical formula connection：无；只影响显示。
- Shiny app block replaced：`decimal <- match(TRUE, round(YU, 1:20) == YU)`。
- R language concepts used：vectorized `round()`, `which()`。
- What could go wrong：raw estimate 正确但 table rounding 不像 Shiny。
- How to inspect/test：默认 `YU=0.43` 时应得到 2。

### 9A.4 `format_interval()`

- Function name：`format_interval()`。
- Exported or internal：internal。
- Inputs：lower, upper, digits。
- Outputs：interval string。
- Plain-English explanation：把两个数字显示成 `[lower,upper]`。
- Mathematical formula connection：无；只是 table formatting。
- Shiny app block replaced：summary table 中 FLCI 的 `paste()` 逻辑。
- R language concepts used：`round()`, `paste0()`。
- What could go wrong：数字本身正确但展示格式错误。
- How to inspect/test：`MissAdapt:::format_interval(0.1125, 0.6075, 2)`。

### 9A.5 `format_percent_shiny()`

- Function name：`format_percent_shiny()`。
- Exported or internal：internal。
- Inputs：numeric value。
- Outputs：percentage string。
- Plain-English explanation：把小数显示成百分比。
- Mathematical formula connection：无；只影响显示。
- Shiny app block replaced：Shiny table percentage display。
- R language concepts used：`round()`, `format()`, `paste0()`。
- What could go wrong：百分比显示不一致。
- How to inspect/test：作为 internal formatter 检查即可。

### 9A.6 `format_percent_from_rounded()`

- Function name：`format_percent_from_rounded()`。
- Exported or internal：internal。
- Inputs：already rounded decimal。
- Outputs：percentage string。
- Plain-English explanation：把 `0.45` 显示为 `45%`。
- Mathematical formula connection：无。
- Shiny app block replaced：summary table percentage display。
- R language concepts used：string formatting。
- What could go wrong：table 显示和 Shiny 不一致。
- How to inspect/test：`MissAdapt:::format_percent_from_rounded(0.45)`。

### 9A.7 `check_missadapt_inputs()`

- Function name：`check_missadapt_inputs()`。
- Exported or internal：exported。
- Inputs：`YU`, `sigmaU`, `YR`, `sigmaR`, `VUR`, `B_FLCI`, `digits`, `return_plot_data`。
- Outputs：checked input list。
- Plain-English explanation：检查用户输入能不能安全进入 estimator calculation。
- Mathematical formula connection：无；保护 Equations (1)-(8) 的计算。
- Shiny app block replaced：UI numeric inputs and slider。
- R language concepts used：lists, conditions, `stop()`。
- What could go wrong：negative SE、invalid `B_FLCI`、non-numeric values 会导致后续错误。
- How to inspect/test：`check_missadapt_inputs(0.43,0.14,0.26,0.09,0.09^2,1)`。

### 9A.8 `compute_variance_components()`

- Function name：`compute_variance_components()`。
- Exported or internal：exported。
- Inputs：`sigmaU`, `sigmaR`, `VUR`。
- Outputs：`VU`, `VR`, `VO`, `sigmaO`, `VUO`, `corr`, `relative_efficiency`。
- Plain-English explanation：把 standard errors 和 covariance 转成后续公式需要的 variance/correlation pieces。
- Mathematical formula connection：Equation (1)。
- Shiny app block replaced：`VU <- sigmaU^2`, `VR <- sigmaR^2`, `VO <- ...`, `corr <- ...`。
- R language concepts used：arithmetic, square root, list return。
- What could go wrong：`corr` 错会让 threshold、risk、FLCI 全错。
- How to inspect/test：默认 `corr≈-0.766`。

### 9A.9 `compute_bias_diagnostics()`

- Function name：`compute_bias_diagnostics()`。
- Exported or internal：exported。
- Inputs：estimates, SEs, variance list, digits。
- Outputs：`YO`, `tO`, display values, warnings。
- Plain-English explanation：计算 `YR - YU` 和 over-identification statistic。
- Mathematical formula connection：Equation (1) and `T_O` definition。
- Shiny app block replaced：diagnostic UI and `YO <- YR - YU`, `tO <- YO / sqrt(VO)`。
- R language concepts used：list access, conditionals。
- What could go wrong：bias direction 或 threshold branch 会错。
- How to inspect/test：默认 `YO=-0.17`, `tO≈-1.585`。

### 9A.10 `lookup_soft_threshold()`

- Function name：`lookup_soft_threshold()`。
- Exported or internal：exported。
- Inputs：`corr`。
- Outputs：`st` and grid metadata。
- Plain-English explanation：用 `abs(corr)` 从 `st_thresholds_grid` 插值得到 soft threshold。
- Mathematical formula connection：Section 4.3 soft-threshold approximation。
- Shiny app block replaced：threshold interpolation block。
- R language concepts used：lookup table, `splinefun()`。
- What could go wrong：主 estimate、risk、coverage 同时偏离。
- How to inspect/test：默认 `st≈0.640`。

### 9A.11 `soft_threshold_delta()`

- Function name：`soft_threshold_delta()`。
- Exported or internal：exported。
- Inputs：`tO`, `st`。
- Outputs：`delta`。
- Plain-English explanation：只保留 `tO` 超过 threshold 的部分。
- Mathematical formula connection：Section 4.3 soft-threshold formula。
- Shiny app block replaced：line 149 inner expression。
- R language concepts used：TRUE/FALSE arithmetic。
- What could go wrong：adjustment 的方向或大小错误。
- How to inspect/test：默认 `soft_threshold_delta(-1.585,0.640)≈-0.945`。

### 9A.12 `compute_gmm_estimator()`

- Function name：`compute_gmm_estimator()`。
- Exported or internal：exported。
- Inputs：`YU`, `YO`, variance list。
- Outputs：`GMM`, `V_GMM`, `se_GMM`。
- Plain-English explanation：restriction 正确时的 efficient estimate。
- Mathematical formula connection：Equation (2)。
- Shiny app block replaced：GMM calculation line。
- R language concepts used：list access, arithmetic。
- What could go wrong：adaptive estimator anchor 错。
- How to inspect/test：默认 `GMM≈0.26`。

### 9A.13 `compute_soft_threshold_estimate()`

- Function name：`compute_soft_threshold_estimate()`。
- Exported or internal：exported。
- Inputs：`YU`, `YO`, variance, `st`, `GMM`, digits。
- Outputs：`tO`, `delta`, `adaptive_st`, display versions。
- Plain-English explanation：计算主 adaptive soft-threshold point estimate。
- Mathematical formula connection：Equation (4) and Section 4.3。
- Shiny app block replaced：adaptive estimate block。
- R language concepts used：helper composition, rounding。
- What could go wrong：最终 reported estimate 错。
- How to inspect/test：默认 raw `adaptive_st≈0.361`，display `0.36`。

### 9A.14 `compute_soft_threshold_risk_Eb()`

- Function name：`compute_soft_threshold_risk_Eb()`。
- Exported or internal：exported。
- Inputs：threshold `l`, optional `b_grid`。
- Outputs：risk component vector。
- Plain-English explanation：计算 risk formula 中 `Eb(l)` 这一块。
- Mathematical formula connection：adaptation risk calculation。
- Shiny app block replaced：local `Eb <- function(l) ...`。
- R language concepts used：vectorization, `pnorm()`, `dnorm()`。
- What could go wrong：max risk 和 regret 错。
- How to inspect/test：`head(compute_soft_threshold_risk_Eb(result$estimates$st))`。

### 9A.15 `compute_risk_functions()`

- Function name：`compute_risk_functions()`。
- Exported or internal：exported。
- Inputs：`corr`, `st`。
- Outputs：risk curves, max risk, max regret。
- Plain-English explanation：比较 soft-threshold risk 和 oracle risk。
- Mathematical formula connection：Equation (3), Equations (5)-(6)。
- Shiny app block replaced：risk calculation block。
- R language concepts used：vectors, ratios, `max()`。
- What could go wrong：summary table 和 plot 错。
- How to inspect/test：默认 `risk_st=0.24`, `regret_st=0.45`。

### 9A.16 `lookup_nonlinear_regret()`

- Function name：`lookup_nonlinear_regret()`。
- Exported or internal：exported。
- Inputs：`corr`。
- Outputs：fully nonlinear regret benchmark。
- Plain-English explanation：只查 fully nonlinear adaptive estimator 的 regret benchmark。
- Mathematical formula connection：paper's nonlinear adaptive benchmark。
- Shiny app block replaced：`regret_nonlinear_function <- splinefun(...)`。
- R language concepts used：`splinefun()`。
- What could go wrong：解释文字中的 comparison 错。
- How to inspect/test：检查 `result$nonlinear_regret` 和 `result$explanation$st_output`。

**Important**：这个函数不计算 fully nonlinear adaptive point estimate。它不影响 `adaptive_st`，不影响 FLCI，不影响 coverage，不影响 `risk_curve_data`。主 estimator 仍然是 adaptive soft-threshold estimator。

### 9A.17 `lookup_flci_critical_value()`

- Function name：`lookup_flci_critical_value()`。
- Exported or internal：exported。
- Inputs：`corr`, `B_FLCI`。
- Outputs：`c_value`。
- Plain-English explanation：从 FLCI grid 查 critical value。
- Mathematical formula connection：Equation (8)。
- Shiny app block replaced：FLCI critical value lookup。
- R language concepts used：matrix row selection, `splinefun()`。
- What could go wrong：interval width 错。
- How to inspect/test：默认 `c_value≈1.768`。

### 9A.18 `compute_flci_rejection_probabilities()`

- Function name：`compute_flci_rejection_probabilities()`。
- Exported or internal：exported。
- Inputs：`corr`, `st`, `c_value`, optional `b_grid`。
- Outputs：`rej_prob` vector。
- Plain-English explanation：用数值积分计算每个 bias grid 上 interval miss 的概率。
- Mathematical formula connection：Equation (8) coverage calculation。
- Shiny app block replaced：coverage integration loop。
- R language concepts used：for loop, nested functions, `integrate()`。
- What could go wrong：best/worst coverage 错。
- How to inspect/test：`range(result$coverage$rejection_probabilities)`。

### 9A.19 `compute_flci_coverage()`

- Function name：`compute_flci_coverage()`。
- Exported or internal：exported。
- Inputs：rejection probabilities。
- Outputs：best/worst coverage。
- Plain-English explanation：把 miss probability 转成 coverage。
- Mathematical formula connection：coverage = 1 - rejection probability。
- Shiny app block replaced：best/worst coverage table entries。
- R language concepts used：`min()`, `max()`, list return。
- What could go wrong：best and worst coverage 可能反过来。
- How to inspect/test：默认 best≈0.973, worst≈0.887。

### 9A.20 `make_summary_table()`

- Function name：`make_summary_table()`。
- Exported or internal：exported。
- Inputs：inputs, variance, estimates, risk, flci, coverage。
- Outputs：data frame。
- Plain-English explanation：生成 Shiny-equivalent summary table。
- Mathematical formula connection：不新增公式；整理公式结果。
- Shiny app block replaced：`renderTable()`。
- R language concepts used：`data.frame()`, string formatting。
- What could go wrong：数值正确但表格显示错。
- How to inspect/test：`result$summary_table`。

### 9A.21 `make_explanation_text()`

- Function name：`make_explanation_text()`。
- Exported or internal：exported。
- Inputs：intermediate result lists。
- Outputs：named text list。
- Plain-English explanation：生成 Shiny-equivalent explanation text。
- Mathematical formula connection：解释 corr、GMM、threshold、risk、FLCI。
- Shiny app block replaced：`renderText()` blocks。
- R language concepts used：`paste()`, `if/else`。
- What could go wrong：文字与数值不一致。
- How to inspect/test：`result$explanation`。

### 9A.22 `make_risk_curve_data()`

- Function name：`make_risk_curve_data()`。
- Exported or internal：exported。
- Inputs：risk list。
- Outputs：risk data frame。
- Plain-English explanation：把 Shiny plot 所需数据返回给用户。
- Mathematical formula connection：risk/oracle comparison。
- Shiny app block replaced：plot data creation block。
- R language concepts used：data frame, vector transformation。
- What could go wrong：plot data 错。
- How to inspect/test：`head(result$risk_curve_data)`。

### 9A.23 `missadapt_soft_threshold()`

- Function name：`missadapt_soft_threshold()`。
- Exported or internal：exported main function。
- Inputs：`YU`, `sigmaU`, `YR`, `sigmaR`, `VUR`, `B_FLCI`, `digits`, `return_plot_data`。
- Outputs：structured `result` object。
- Plain-English explanation：把所有 helper 串成完整 Shiny-equivalent calculation。
- Mathematical formula connection：Equations (1)-(8) as implemented in Shiny app。
- Shiny app block replaced：`observeEvent(input$compute, { ... })`。
- R language concepts used：function orchestration, lists, S3 class。
- What could go wrong：pipeline 顺序错会造成 output mismatch。
- How to inspect/test：`result <- missadapt_soft_threshold()`。

### 9A.24 `print.missadapt_soft_threshold()`

- Function name：`print.missadapt_soft_threshold()`。
- Exported or internal：S3 method。
- Inputs：result object。
- Outputs：console text。
- Plain-English explanation：让 `print(result)` 显示关键结果。
- Mathematical formula connection：无新公式。
- Shiny app block replaced：简短版 summary display。
- R language concepts used：S3 method。
- What could go wrong：不影响计算，只影响展示。
- How to inspect/test：`print(result)`。

### 9A.25 `summary.missadapt_soft_threshold()`

- Function name：`summary.missadapt_soft_threshold()`。
- Exported or internal：S3 method。
- Inputs：result object。
- Outputs：summary table。
- Plain-English explanation：让 `summary(result)` 返回 Shiny-equivalent table。
- Mathematical formula connection：无新公式。
- Shiny app block replaced：`renderTable()` output。
- R language concepts used：S3 method。
- What could go wrong：不影响计算，只影响 summary access。
- How to inspect/test：`summary(result)`。

### 9A.26 `plot.missadapt_soft_threshold()`

- Function name：`plot.missadapt_soft_threshold()`。
- Exported or internal：S3 method。
- Inputs：result object。
- Outputs：base R plot。
- Plain-English explanation：把 risk curve data 画出来。
- Mathematical formula connection：risk/oracle plot。
- Shiny app block replaced：`renderPlot()`。
- R language concepts used：S3 method, base graphics。
- What could go wrong：图显示错，但 `risk_curve_data` 仍可直接检查。
- How to inspect/test：`plot(result)`。

---

# 10. Default numerical walkthrough

默认 Shiny example：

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

| Step | Calculation | Value | Meaning | Where in result | Function | Paper link |
|---|---|---:|---|---|---|---|
| 1 | `YU` | `0.43` | unrestricted estimate | `result$inputs$YU` | input | Intro example |
| 2 | `sigmaU` | `0.14` | SE of `YU` | `result$inputs$sigmaU` | input | Equation (1) |
| 3 | `YR` | `0.26` | restricted estimate | `result$inputs$YR` | input | Intro example |
| 4 | `sigmaR` | `0.09` | SE of `YR` | `result$inputs$sigmaR` | input | Equation (1) |
| 5 | `VU = sigmaU^2` | `0.0196` | variance of `YU` | `result$variance_components$VU` | `compute_variance_components()` | Equation (1) |
| 6 | `VR = sigmaR^2` | `0.0081` | variance of `YR` | `result$variance_components$VR` | `compute_variance_components()` | Equation (1) |
| 7 | `YO = YR - YU` | `-0.17` | difference / bias signal | `result$diagnostics$YO` | `compute_bias_diagnostics()` | Equation (1) |
| 8 | `VO = VR - 2*VUR + VU` | `0.0115` | variance of difference | `result$variance_components$VO` | `compute_variance_components()` | Equation (1) |
| 9 | `sigmaO = sqrt(VO)` | `0.1072` | SE of difference | `result$variance_components$sigmaO` | `compute_variance_components()` | Equation (1) |
| 10 | `VUO = VUR - VU` | `-0.0115` | covariance with difference | `result$variance_components$VUO` | `compute_variance_components()` | Equation (1) |
| 11 | `corr` | `-0.766` | correlation between `YU` and `YO` | `result$variance_components$corr` | `compute_variance_components()` | Equation (1) |
| 12 | `tO = YO / sigmaO` | `-1.585` | over-ID statistic | `result$estimates$tO` | `compute_soft_threshold_estimate()` | Equation (4) |
| 13 | `st` | `0.640` | soft threshold | `result$estimates$st` | `lookup_soft_threshold()` | Section 4.3 |
| 14 | `GMM` | `0.26` | efficient estimate under restriction | `result$estimates$GMM` | `compute_gmm_estimator()` | Equation (2) |
| 15 | `delta = tO + st` | `-0.945` | correction after threshold | `result$estimates$delta` | `soft_threshold_delta()` | Section 4.3 |
| 16 | `adaptive_st` | `0.361` | raw adaptive estimate | `result$estimates$adaptive_st` | `compute_soft_threshold_estimate()` | Equation (4) |
| 17 | displayed estimate | `0.36` | rounded table estimate | `result$estimates$adaptive_st_display` | display rule | Shiny display |
| 18 | `risk_st` | `0.24` | max risk minus 1 | `result$risk$risk_st` | `compute_risk_functions()` | Equation (3) |
| 19 | `regret_st` | `0.45` | max regret | `result$risk$regret_st` | `compute_risk_functions()` | Equation (3) |
| 20 | `c_value` | `1.768` | FLCI multiplier | `result$flci$c_value` | `lookup_flci_critical_value()` | Equation (8) |
| 21 | FLCI | `[0.11, 0.61]` | adaptive interval | `result$flci` | FLCI helpers | Equation (8) |
| 22 | best coverage | `0.973` | best-case coverage over grid | `result$coverage$best_coverage` | `compute_flci_coverage()` | Equation (8) |
| 23 | worst coverage | `0.887` | worst-case coverage over grid | `result$coverage$worst_coverage` | `compute_flci_coverage()` | Equation (8) |

`adaptive_st = 0.361...` 但 table 显示 `0.36`，因为 Shiny app 根据 `YU=0.43` 推断显示两位小数。这是 display rounding，不是公式改变。

---

# 11. How to run the package locally

## 11.1 Open RStudio and set working directory

在 RStudio 中打开这个 repository。确认工作目录是 package 根目录。运行：

```r
list.files()
```

你应该看到类似：

```text
DESCRIPTION
R
shiny
inst
docs
tests
```

如果看不到这些，说明你不在正确 folder。

## 11.2 Load the local package

如果没有安装 devtools：

```r
install.packages("devtools")
```

然后：

```r
devtools::load_all()
```

`install.packages("devtools")` 是安装 R package 开发工具。`devtools::load_all()` 是把当前本地 package 临时加载到 R session，不需要永久安装。

## 11.3 Run the default example

```r
result <- missadapt_soft_threshold()
result
result$summary_table
result$explanation
result$variance_components
result$diagnostics
result$estimates
result$risk
result$flci
result$coverage
head(result$risk_curve_data)
plot(result)
```

你应该看到：

- printed result 显示 adaptive estimate about `0.36`。
- `summary_table` 有 Estimate、Std Error、Threshold、Max Regret、Max Risk、FLCI、Best coverage、Worst coverage。
- `variance_components$corr` 约为 `-0.766`。
- `estimates$st` 约为 `0.640`。
- `estimates$adaptive_st` 约为 `0.361`。
- `flci$c_value` 约为 `1.768`。

## 11.4 Run tests and checks

```r
devtools::test()
devtools::check()
```

`devtools::test()` 会运行 `tests/` 里的自动测试，确认默认例子的关键数字没有变。`devtools::check()` 会做更完整的 package health check，包括能否安装、帮助文档是否完整、tests 是否通过。对初学者来说，tests/checks 就像“自动化审计清单”。

---

# 12. How to verify correctness

## 12.1 Audit checklist

1. Does the package load?

```r
devtools::load_all()
```

2. Does the default example run?

```r
result <- missadapt_soft_threshold()
```

3. Does the table appear?

```r
result$summary_table
```

Expected rows：Estimate、Std Error、Threshold、Max Regret、Max Risk、FLCI、Best coverage、Worst coverage。

4. Are key numbers correct?

```r
c(
  corr = result$variance_components$corr,
  tO = result$estimates$tO,
  GMM = result$estimates$GMM,
  st = result$estimates$st,
  adaptive_st = result$estimates$adaptive_st
)
```

Expected approximate values：

- `corr ≈ -0.766`
- `tO ≈ -1.585`
- `GMM ≈ 0.26`
- `st ≈ 0.640`
- `adaptive_st ≈ 0.361`

5. Does the displayed estimate equal about `0.36`?

```r
result$estimates$adaptive_st_display
```

6. Does FLCI exist?

```r
result$flci
```

7. Does coverage exist?

```r
result$coverage
```

8. Does risk plot data exist?

```r
head(result$risk_curve_data)
```

9. Does `lookup_nonlinear_regret()` only affect benchmark/explanation and not the main estimate?

Read the main function `missadapt_soft_threshold()` in `R/missadapt-soft-threshold.R`。你会看到 `nonlinear_regret <- lookup_nonlinear_regret(...)` 后，它只传进 `make_explanation_text()`，没有进入 `compute_soft_threshold_estimate()`、FLCI、coverage、risk curve data。

---

# 13. Common beginner confusions

1. **为什么 R package 不再用 `input$YU`？**  
   `input$YU` 是 Shiny 网页输入对象。package 没有网页，所以用函数参数 `YU`。

2. **为什么不再用 `output$values`？**  
   `output$values` 是 Shiny 渲染网页表格的地方。package 返回 `result$summary_table`。

3. **为什么不需要 Shiny？**  
   因为 estimator 计算本身只是 R 数学运算，不需要网页框架。

4. **为什么 `result$summary_table` 替代 Shiny table？**  
   它包含同样的 estimate、standard error、threshold、regret、risk、FLCI、coverage 信息。

5. **为什么 `result$explanation` 替代 Shiny text？**  
   Shiny 的 `renderText()` 变成普通 character strings。

6. **为什么 `result$risk_curve_data` 替代 Shiny plot data？**  
   Shiny 直接画图；package 把画图数据返回给你，也提供 `plot(result)`。

7. **为什么 `grid.R` 有很多 hard-coded numbers？**  
   这些是预计算 lookup table，不是手写猜测。Shiny app 原本就依赖它们。

8. **lookup table 是不是作弊？**  
   不是。复杂 minimax/critical-value 计算提前算好，用户运行时插值使用，是常见做法。

9. **为什么 package copy `grid.R` 到 `inst/extdata/`？**  
   因为安装 package 后不能依赖用户当前 working directory 有 `grid.R`。

10. **为什么避免 `source("grid.R")`？**  
    它容易找错文件或找不到文件。`system.file()` 更稳定。

11. **为什么 raw numbers 和 displayed rounded numbers 不同？**  
    raw number 用于计算，display number 用于表格。不要用 table display 反推精确公式。

12. **为什么 `adaptive_st = 0.361...` 但 table shows `0.36`？**  
    因为 Shiny app 按 `YU=0.43` 显示两位小数。

13. **max risk 和 max regret 为什么不同？**  
    max risk 是自己的最大 risk；max regret 是相对 oracle 的最大比例差。

14. **coverage 为什么不是 exactly 95%？**  
    Adaptive interval center 随数据变化，coverage 在不同 bias 情况下不同。

15. **`lookup_nonlinear_regret()` 是否表示 package 实现了 nonlinear estimator？**  
    不是。它只查 benchmark regret。

16. **为什么拆很多小函数？**  
    因为小函数更容易读、测、对照 Shiny block 和论文公式。

17. **tests 为什么重要？**  
    tests 能快速提醒你：默认例子的关键数字是否被无意改坏。

18. **`devtools::load_all()` 和 installing package 有什么区别？**  
    `load_all()` 适合开发时临时加载；install 是把 package 安装进 library。

19. **roxygen2 做什么？**  
    roxygen2 通常从 `#'` 注释生成 `man/` 和 `NAMESPACE`。本项目当前手写了这些文件。

20. **testthat 做什么？**  
    testthat 是 R 常见测试框架。当前项目也有 base R test，所以即使未安装 testthat，也能检查核心数值。

---

# 14. Implementation story: how the Shiny app became R code

## 14.1 Old Shiny structure

Shiny app 有两个主要部分：

- UI section：input boxes、slider、button、table output、text output、plot output。
- Server section：读取 `input$...`，计算数值，然后把结果送到 `output$...`。

旧 app 的用户体验是网页式的。用户看不到中间 list，只看到网页输出。

## 14.2 New R package structure

R package 有：

- one main user-facing function：`missadapt_soft_threshold()`。
- many helper functions：每个函数对应一个 Shiny calculation block。
- package lookup table：`inst/extdata/shiny-grid.R`。
- result object：包含 table、explanation、risk、FLCI、coverage。
- S3 methods：`print()`、`summary()`、`plot()`。

## 14.3 Conversion mapping

- `input$YU` became argument `YU`。
- `input$sigmaU` became argument `sigmaU`。
- `input$slider` became `B_FLCI`。
- `output$values` became `result$summary_table`。
- `output$corr_output`, `output$estimate_output`, `output$st_output`, `output$cv_output` became `result$explanation`。
- `output$plot` became `result$risk_curve_data` and `plot(result)`。
- `source("grid.R")` became package-internal lookup loading via `system.file()`。

## 14.4 Why split into subfunctions?

拆成 subfunctions 有五个好处：

1. easier to test；
2. easier to understand；
3. easier to map to paper formulas；
4. easier to detect errors；
5. easier for a beginner to read one small block at a time。

这也是本 package 适合审计和学习的主要原因。

---

# 15. Final study plan for the user

## Session 1

读 Sections 1-3。运行：

```r
result <- missadapt_soft_threshold()
result$summary_table
```

目标：先知道项目在做什么，不纠结公式细节。

## Session 2

读 Section 7.1。打开 `compute_variance_components()`。检查 `VU`, `VR`, `VO`, `sigmaO`, `corr`。

## Session 3

读 Section 7.2。打开 `compute_gmm_estimator()`。理解为什么默认例子中 `GMM≈0.26`。

## Session 4

读 Section 7.4 和 7.6。检查 `soft_threshold_delta()` 和 `compute_soft_threshold_estimate()`。理解 `delta≈-0.945`。

## Session 5

读 Section 7.3 和 7.5。检查 `compute_risk_functions()`。区分 max risk 和 max regret。

## Session 6

读 Section 7.7。检查 `lookup_flci_critical_value()`、`compute_flci_rejection_probabilities()`、`compute_flci_coverage()`。

## Session 7

运行 Section 12 的 audit checklist。把 package 输出与 Shiny app 默认输出对比。

---

# 16. Word document formatting notes

本 Word 文件按 reference-guide/manual 的形式组织：

- title page；
- manual table of contents；
- numbered headings；
- tables；
- code blocks；
- formula-style blocks；
- callout notes such as “Beginner note”, “Common mistake”, “Check yourself”；
- step-by-step instructions；
- paper theory、economic intuition、Shiny app code、R package code、R mini-lesson 分开说明。

如果 Word 目录不是自动目录，请使用开头的手动目录。公式 page number 可能随 PDF version 变化，因此本手册优先用 formula number 和 section name。

---

# 17. Final notes and assumptions

1. 本手册没有修改 estimator implementation。
2. 本手册没有使用 Zenodo 作为 source of truth。
3. 本手册没有使用 Matlab `.mat` 文件。
4. 本手册没有把 fully nonlinear adaptive estimator 静默引入为 point estimator。
5. 对论文位置的引用优先使用 equation number；没有稳定确认的 PDF page number 不强行写出。
6. 默认数值来自当前 package 运行结果：`corr≈-0.766`、`tO≈-1.585`、`GMM≈0.26`、`st≈0.640`、`adaptive_st≈0.361`、displayed estimate `0.36`。

**Recommended next step**：先读 Sections 1-3，运行默认例子，再用 Sections 7、10、12 做公式-by-公式审计。
