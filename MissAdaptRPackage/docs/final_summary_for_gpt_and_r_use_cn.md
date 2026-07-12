# MissAdapt 当前工作总结：给后续 GPT 和给自己在 R 中复现 Shiny App 的操作指南

生成日期：2026-07-12  
当前工作目录：`/Users/lichuxuan/Documents/RA`

---

# 1. 一句话结论

当前这个 repository 已经把 GitHub Shiny app 中的 **adaptive soft-threshold calculator** 转成了一个普通 R package。你现在可以在 R 里调用：

```r
result <- missadapt_soft_threshold()
```

来得到和 Shiny app 默认例子相同类型的结果：estimate、summary table、explanation text、risk curve data、FLCI、coverage。

但是要注意：

1. 当前 package 复现的是 Shiny app 里的 **soft-threshold point estimator**。
2. 当前 package 没有把论文里的 fully nonlinear adaptive estimator 静默实现成最终 point estimate。
3. `lookup_nonlinear_regret()` 只用于查 fully nonlinear estimator 的 regret benchmark，主要用于解释和比较，不改变最终估计值。
4. lookup tables 来自当前 repository 的 `shiny/grid.R`，不是 Zenodo，也不是 Matlab 外部复制包。
5. 与实证 DR DID 有关的数值，例如 `YU = 0.0008760583`，还没有在这个总结中完成 provenance audit；后续必须单独审计来源后才能作为 adaptive input 使用。

---

# 2. 当前已经完成的文档

已经生成的主要文档：

```text
/Users/lichuxuan/Documents/RA/docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md
/Users/lichuxuan/Documents/RA/docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.docx
/Users/lichuxuan/Documents/RA/docs/final_summary_for_gpt_and_r_use_cn.md
```

其中：

| 文件 | 用途 |
|---|---|
| `MissAdapt_Shiny_to_RPackage_Beginner_Guide.md` | 详细中文审计文档，解释每个 helper function、公式、Shiny-to-package 映射 |
| `MissAdapt_Shiny_to_RPackage_Beginner_Guide.docx` | 同内容 Word 版，适合交给老师或自己阅读 |
| `final_summary_for_gpt_and_r_use_cn.md` | 当前这份总结，适合直接复制给 GPT 继续工作，也适合自己按步骤在 R 中尝试 |

---

# 3. 参考依据，也就是这份总结依据了哪些文件

当前 MissAdapt package conversion 的 source of truth 是：

```text
/Users/lichuxuan/Documents/RA/shiny/app.R
/Users/lichuxuan/Documents/RA/shiny/grid.R
/Users/lichuxuan/Documents/RA/R/missadapt-soft-threshold.R
/Users/lichuxuan/Documents/RA/inst/extdata/shiny-grid.R
/Users/lichuxuan/Documents/RA/tests/test-missadapt.R
/Users/lichuxuan/Documents/RA/tests/testthat/test-shiny-equivalence.R
/Users/lichuxuan/Documents/RA/DESCRIPTION
/Users/lichuxuan/Documents/RA/NAMESPACE
/Users/lichuxuan/Documents/RA/README.md
```

具体含义：

| 文件 | 作用 |
|---|---|
| `shiny/app.R` | 原 Shiny app 的 UI 和 server calculation，是拆分公式逻辑的主要依据 |
| `shiny/grid.R` | 原 Shiny app 使用的 lookup tables，是 threshold、risk、FLCI critical value 等 lookup 的依据 |
| `inst/extdata/shiny-grid.R` | package 内部保存 lookup tables 的位置，安装 package 后仍然能读取 |
| `R/missadapt-soft-threshold.R` | 当前 R package 的主实现文件，把 Shiny server blocks 拆成普通 R functions |
| `tests/test-missadapt.R` | 默认例子的数值测试，检查输出是否符合预期 |
| `tests/testthat/test-shiny-equivalence.R` | 公式级测试，检查 package 结果是否等于 Shiny server formula blocks |
| `DESCRIPTION` | package metadata，说明 package 目标是 Shiny soft-threshold calculator 的 package version |
| `NAMESPACE` | 导出函数列表 |
| `README.md` | 背景说明，只作为上下文，不作为当前 Shiny conversion 的唯一依据 |

不作为当前实现 source of truth 的材料：

```text
Zenodo
Matlab .mat 文件
外部 replication package code
未审计过的实证报告输出
```

---

# 4. 当前 package 做了什么

原来的 Shiny app 逻辑是：

```text
网页输入 YU, sigmaU, YR, sigmaR, VUR, B_FLCI
点击 Adapt
server 计算 variance components、over-ID statistic、soft threshold、GMM、adaptive estimate、risk、FLCI、coverage
网页显示 table、text、plot
```

现在 R package 的逻辑是：

```text
在 R 里调用 missadapt_soft_threshold()
package 按 Shiny server 同样顺序计算
返回一个 result 对象
result 对象里保存 table、text、risk data、FLCI、coverage
```

也就是说，Shiny app 的“网页显示”被替换成了 R object：

```r
result$summary_table
result$explanation
result$risk_curve_data
result$flci
result$coverage
```

---

# 5. Shiny app 到 R package 的主要映射

| Shiny app 中的逻辑 | R package 中的函数 | 说明 |
|---|---|---|
| 输入框读取 `YU`, `sigmaU`, `YR`, `sigmaR`, `VUR`, `B_FLCI` | `check_missadapt_inputs()` | 检查输入是否合法 |
| `source("grid.R")` | `missadapt_lookup_tables()` | 从 package 内部读取 `inst/extdata/shiny-grid.R` |
| 计算 `VU`, `VR`, `VO`, `sigmaO`, `VUO`, `corr` | `compute_variance_components()` | 所有后续公式都依赖这些 variance pieces |
| 计算 `YO = YR - YU` 和 `tO` | `compute_bias_diagnostics()` | over-identification diagnostic |
| 根据 `corr` 查 soft threshold | `lookup_soft_threshold()` | 使用 `shiny/grid.R` 中的 threshold grid |
| 计算 GMM estimate | `compute_gmm_estimator()` | restriction 正确时的 efficient anchor |
| 计算 soft-threshold adjustment | `soft_threshold_delta()` | 对 `tO` 做 soft-threshold |
| 计算最终 adaptive estimate | `compute_soft_threshold_estimate()` | 当前 package 的主 point estimator |
| 计算 risk 和 regret | `compute_risk_functions()` | 生成 risk curve 和 max regret |
| 查 nonlinear regret benchmark | `lookup_nonlinear_regret()` | 只用于 benchmark/explanation，不是最终 point estimate |
| 查 FLCI critical value | `lookup_flci_critical_value()` | 用 `B_FLCI` 和 `corr` 查 critical value |
| 数值积分计算 rejection probabilities | `compute_flci_rejection_probabilities()` | 计算 coverage 所需对象 |
| 计算 best/worst coverage | `compute_flci_coverage()` | `coverage = 1 - rejection probability` |
| Shiny table | `make_summary_table()` | 返回 data frame |
| Shiny explanation text | `make_explanation_text()` | 返回 text list |
| Shiny plot data | `make_risk_curve_data()` | 返回画图用 data frame |
| 一键运行整个 Shiny calculator | `missadapt_soft_threshold()` | 最重要的用户入口函数 |

---

# 6. 默认 Shiny app 例子在 R package 中如何运行

## 6.1 打开 R 或 RStudio

打开 RStudio 后，先确认你所在的目录。如果不是当前 package 目录，就运行：

```r
setwd("/Users/lichuxuan/Documents/RA")
```

检查当前目录：

```r
getwd()
```

你应该看到：

```text
/Users/lichuxuan/Documents/RA
```

## 6.2 安装当前本地 package

因为这个 package 不是从 CRAN 安装，而是本地文件夹，所以运行：

```r
install.packages(".", repos = NULL, type = "source")
```

如果 R 提示 package 已经安装过，也可以先移除再装：

```r
remove.packages("MissAdapt")
install.packages(".", repos = NULL, type = "source")
```

如果你不想改全局 library，也可以指定一个临时或个人 library。不过新手阶段建议先用上面的简单方式。

## 6.3 加载 package

```r
library(MissAdapt)
```

如果没有报错，说明 package 可以用了。

## 6.4 运行默认例子

```r
result <- missadapt_soft_threshold()
```

这个默认例子等价于：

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

这里：

| 参数 | 含义 | 默认值 |
|---|---|---|
| `YU` | unrestricted estimate | `0.43` |
| `sigmaU` | standard error of `YU` | `0.14` |
| `YR` | restricted estimate | `0.26` |
| `sigmaR` | standard error of `YR` | `0.09` |
| `VUR` | covariance between `YU` and `YR` | `sigmaR^2 = 0.09^2` |
| `B_FLCI` | FLCI bias bound in units of `std(YR - YU)` | `1` |

## 6.5 查看最像 Shiny app 的简洁输出

```r
print(result)
```

当前测试得到的输出是：

```text
MissAdapt soft-threshold result
  Adaptive soft-threshold estimate: 0.36
  Threshold: 0.64
  FLCI: [0.11,0.61]
  Best/Worst coverage: 97% / 89%
```

## 6.6 查看 Shiny table 对应的结果

```r
summary(result)
```

或者：

```r
result$summary_table
```

当前默认例子应当类似：

```text
       Estimator        Y_U    Y_R Soft_threshold
1       Estimate       0.43   0.26           0.36
2      Std Error     (0.14) (0.09)           <NA>
3      Threshold       <NA>   <NA>           0.64
4     Max Regret       142%    Inf            45%
5       Max Risk         0%    Inf            24%
6           FLCI [0.16,0.7]   <NA>    [0.11,0.61]
7  Best coverage        95%   <NA>            97%
8 Worst coverage        95%   <NA>            89%
```

## 6.7 查看每一步中间结果

```r
result$inputs
result$variance_components
result$diagnostics
result$estimates
result$risk
result$flci
result$coverage
```

默认例子中几个重要数值是：

```text
corr ≈ -0.7659861
tO ≈ -1.585258
soft-threshold cutoff st ≈ 0.6401900
GMM = 0.26
adaptive_st raw ≈ 0.3613473
adaptive_st displayed = 0.36
FLCI lower ≈ 0.1125318
FLCI upper ≈ 0.6074682
best coverage ≈ 0.9733364
worst coverage ≈ 0.8872710
```

## 6.8 查看 Shiny explanation text 对应内容

```r
result$explanation
```

如果想一条一条打印：

```r
cat(result$explanation$estimate_output, "\n\n")
cat(result$explanation$st_output, "\n\n")
cat(result$explanation$flci_output, "\n\n")
```

## 6.9 查看 plot data

Shiny app 里是直接画图；package 中先返回画图数据：

```r
head(result$risk_curve_data)
```

这个 data frame 包含：

```text
b_grid
b_grid_scale
Y_U
Soft_threshold
Oracle
```

## 6.10 画出 risk plot

```r
plot(result)
```

如果想保存成图片：

```r
png("missadapt_risk_plot.png", width = 900, height = 650)
plot(result)
dev.off()
```

---

# 7. 如何用自己的实证输入替换默认 Shiny 输入

假设你已经有自己的四个估计输入：

```text
YU      unrestricted estimate
sigmaU  standard error of YU
YR      restricted estimate
sigmaR  standard error of YR
VUR     covariance between YU and YR
```

那么可以这样运行：

```r
result_empirical <- missadapt_soft_threshold(
  YU = YOUR_YU,
  sigmaU = YOUR_SIGMAU,
  YR = YOUR_YR,
  sigmaR = YOUR_SIGMAR,
  VUR = YOUR_VUR,
  B_FLCI = 1
)
```

把 `YOUR_YU` 等替换成真实数字。例如：

```r
result_empirical <- missadapt_soft_threshold(
  YU = 0.0008760583,
  sigmaU = 0.013507,
  YR = -0.0177,
  sigmaR = 0.006433,
  VUR = 0.00003388,
  B_FLCI = 1
)
```

但是这组数字目前必须小心：`0.0008760583` 的 provenance 还没有在这里完成审计。它可能是 DR DID dynamic/event-window aggregate，而不一定是 `aggte(type = "simple")`。所以这段代码只能作为“技术上怎么输入”的例子，不能当成最终实证结论。

运行后查看：

```r
print(result_empirical)
result_empirical$summary_table
result_empirical$explanation
result_empirical$flci
result_empirical$coverage
plot(result_empirical)
```

---

# 8. 如果不知道 `VUR` 怎么办

`VUR` 是 `YU` 和 `YR` 的 covariance。MissAdapt 需要它，因为 adaptive estimator 不只依赖两个 point estimates 和两个 standard errors，还依赖两个估计量之间的相关性。

## 8.1 如果你有 correlation

如果你知道：

```text
rho = Corr(YU, YR)
```

那么：

```r
VUR <- rho * sigmaU * sigmaR
```

然后：

```r
result <- missadapt_soft_threshold(
  YU = YU,
  sigmaU = sigmaU,
  YR = YR,
  sigmaR = sigmaR,
  VUR = VUR,
  B_FLCI = 1
)
```

## 8.2 如果你暂时采用 Shiny 默认假设

Shiny 默认例子使用：

```r
VUR <- sigmaR^2
```

这对应 efficient restricted covariance case。当前 package 的默认参数也是：

```r
VUR = sigmaR^2
```

但是实证项目里不要随便默认使用它。正式报告前最好通过 bootstrap 或同一数据过程计算 covariance。

## 8.3 如果 covariance 来自 bootstrap

你应该确认 bootstrap 的 `YU` 定义、`YR` 定义、样本、controls、aggregation type 都和 point estimate 一致。

如果 point estimate 用的是 dynamic DR DID，但 covariance 用的是 simple DR DID，就不一致，adaptive result 需要重算。

---

# 9. 怎么判断 package 结果是否和 Shiny app 一样

最简单的检查是默认例子：

```r
library(MissAdapt)
result <- missadapt_soft_threshold()
print(result)
summary(result)
```

应该看到：

```text
Adaptive soft-threshold estimate: 0.36
Threshold: 0.64
FLCI: [0.11,0.61]
Best/Worst coverage: 97% / 89%
```

更严格的检查是运行测试：

```bash
cd /Users/lichuxuan/Documents/RA
R CMD check .
```

这是终端命令，不是在 R console 里运行。如果在 RStudio 里，不方便直接跑 `R CMD check`，可以打开 macOS Terminal 后运行上面两行。

当前 repository 中的测试依据：

```text
tests/test-missadapt.R
tests/testthat/test-shiny-equivalence.R
```

其中 `tests/testthat/test-shiny-equivalence.R` 会直接用 Shiny app formula blocks 重新算：

```r
VU <- sigmaU^2
VR <- sigmaR^2
VO <- VR - 2 * VUR + VU
VUO <- VUR - VU
corr <- VUO / sqrt(VO) / sqrt(VU)
YO <- YR - YU
tO <- YO / sqrt(VO)
GMM <- YU - VUO / VO * YO
adaptive_st <- VUO / sqrt(VO) * soft_threshold_delta + GMM
```

然后检查 package 的 `result$estimates$adaptive_st` 是否一样。

---

# 10. 给后续 GPT 的可复制上下文

下面这一段可以直接复制给 GPT，让它知道当前状态和边界。

```text
You are working with the local MissAdapt R package repository:

/Users/lichuxuan/Documents/RA

Current goal:
Help continue from an already-created package conversion of the GitHub MissAdapt Shiny app. Do not use Zenodo as source of truth unless explicitly approved. Do not silently import external replication package code. The source of truth for the Shiny-to-package conversion is:

- shiny/app.R
- shiny/grid.R
- R/missadapt-soft-threshold.R
- inst/extdata/shiny-grid.R
- tests/test-missadapt.R
- tests/testthat/test-shiny-equivalence.R
- DESCRIPTION
- NAMESPACE
- README.md only as context

Important conclusion:
The package implements the Shiny app's adaptive soft-threshold calculator as ordinary R functions. The user-facing entry point is:

result <- missadapt_soft_threshold()

Default result expected:
- adaptive soft-threshold estimate displayed as 0.36
- threshold about 0.64
- FLCI [0.11, 0.61]
- best/worst coverage 97% / 89%

Important distinction:
The current point estimator is the soft-threshold adaptive estimator from the Shiny app. The package does not silently implement the fully nonlinear adaptive estimator as the final point estimate. lookup_nonlinear_regret() only retrieves a fully nonlinear regret benchmark for comparison/explanation.

Existing docs:
- docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md
- docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.docx
- docs/final_summary_for_gpt_and_r_use_cn.md

If asked how to reproduce the Shiny app in R:
1. setwd("/Users/lichuxuan/Documents/RA")
2. install.packages(".", repos = NULL, type = "source")
3. library(MissAdapt)
4. result <- missadapt_soft_threshold()
5. print(result)
6. summary(result)
7. result$explanation
8. head(result$risk_curve_data)
9. plot(result)

If asked to use empirical values such as YU = 0.0008760583 and YR = -0.0177:
Do not treat them as verified. There is a separate provenance concern that 0.0008760583 may be a dynamic/event-window DR DID aggregate rather than aggte(type = "simple"). Before using it in final adaptive analysis, run a rigorous provenance audit in:

/Users/lichuxuan/Documents/论文

Relevant folders may include:
- empirical_report/
- empirical_report_final/
- replication_sources/
- analysis/

The audit must trace the exact source of 0.0008760583, treatment definition, aggregation type, controls, bootstrap covariance consistency, and whether previous adaptive inputs were internally consistent.

Do not continue to new adaptive estimates until the provenance audit is complete.
```

---

# 11. 后续 provenance audit 的提醒

你附上的另一个任务是关于 controlled DR DID / adaptive analysis 的严格 provenance audit。那个任务的项目根目录不是当前 package repo，而是：

```text
/Users/lichuxuan/Documents/论文
```

它要审计的问题包括：

1. `0.0008760583` 到底从哪里来。
2. 它是不是 `aggte(type = "simple")`。
3. 它是不是 dynamic/event-window aggregate。
4. `YR = -0.0177` 的 TWFE treatment definition 是什么。
5. `_intra` 和 `wrkyr >= branch_reform` 是否不同。
6. 如果 `wrkyr >= branch_reform` 是 Baker code 构造的，必须叫 `Baker-code constructed treatment`，不能随便叫“我构造的 treatment”。
7. bootstrap covariance 是否和 `YU` 的 aggregation type 一致。
8. 之前 adaptive result 是否 internally consistent。

这个 provenance audit 当前没有在这份 MissAdapt package 总结中执行。它应该作为单独任务执行，并生成新的 audit folder，例如：

```text
empirical_report/diagnostics/provenance_audit_10/
```

在 provenance audit 完成前，不建议把 `0.0008760583` 当成已经验证的 final `YU`。

---

# 12. 自己在 R 里最推荐的练习顺序

## 第一步：只跑默认例子

```r
setwd("/Users/lichuxuan/Documents/RA")
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)

result <- missadapt_soft_threshold()
print(result)
summary(result)
```

目标：确认 package 可以运行，输出和 Shiny 默认例子一致。

## 第二步：查看 result 里面有什么

```r
names(result)
```

你会看到类似：

```text
inputs
variance_components
diagnostics
estimates
risk
nonlinear_regret
flci
coverage
summary_table
explanation
risk_curve_data
```

逐个查看：

```r
result$inputs
result$variance_components
result$diagnostics
result$estimates
result$flci
result$coverage
```

目标：理解 Shiny app 原来网页上没有完全显示的中间计算。

## 第三步：看公式核心变量

```r
result$diagnostics$YO
result$estimates$tO
result$variance_components$corr
result$estimates$st
result$estimates$GMM
result$estimates$adaptive_st
```

这些变量对应：

| 变量 | 含义 |
|---|---|
| `YO` | `YR - YU` |
| `tO` | over-ID statistic，`YO / std(YR - YU)` |
| `corr` | `YU` 和 `YR - YU` 的 correlation |
| `st` | soft-threshold cutoff |
| `GMM` | restricted model 正确时的 efficient estimate |
| `adaptive_st` | 最终 raw soft-threshold adaptive estimate |

## 第四步：换成自己的输入，但只做技术测试

```r
result_trial <- missadapt_soft_threshold(
  YU = 0.0008760583,
  sigmaU = 0.013507,
  YR = -0.0177,
  sigmaR = 0.006433,
  VUR = 0.00003388,
  B_FLCI = 1,
  digits = 4
)

print(result_trial)
result_trial$summary_table
result_trial$explanation
plot(result_trial)
```

注意：这一步只是学习 package 怎么用，不代表这些输入已经被 provenance audit 验证。

## 第五步：保存结果

```r
write.csv(result$summary_table, "missadapt_summary_table.csv", row.names = FALSE)
write.csv(result$risk_curve_data, "missadapt_risk_curve_data.csv", row.names = FALSE)

capture.output(print(result), file = "missadapt_print_output.txt")
capture.output(summary(result), file = "missadapt_summary_output.txt")
```

保存图：

```r
png("missadapt_risk_plot.png", width = 900, height = 650)
plot(result)
dev.off()
```

---

# 13. 常见错误提醒

## 错误 1：把 `lookup_nonlinear_regret()` 当成最终 estimator

不要这样理解。当前最终 point estimate 是：

```r
result$estimates$adaptive_st
```

`lookup_nonlinear_regret()` 只是 benchmark。

## 错误 2：把 README 里的 broader functions 当成当前 conversion 的唯一依据

当前 conversion 主要依据：

```text
shiny/app.R
shiny/grid.R
R/missadapt-soft-threshold.R
```

README 只是背景。

## 错误 3：没有安装 package，直接 source R 文件

不推荐新手直接：

```r
source("R/missadapt-soft-threshold.R")
```

因为 lookup table 用 `system.file()` 从 package 内部读取。更稳妥的方式是：

```r
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)
```

## 错误 4：忘记 covariance

只给 `YU`, `sigmaU`, `YR`, `sigmaR` 不够。正式实证需要可信的：

```r
VUR = Cov(YU, YR)
```

## 错误 5：把未经审计的 `0.0008760583` 直接当最终 `YU`

不要直接这样做。它必须先经过 provenance audit，确认是 simple ATT 还是 dynamic/event-window aggregate，并确认 covariance 是否匹配。

---

# 14. 最后建议

如果你只是想确认 package 能不能达到 Shiny app 一样的效果，直接跑：

```r
setwd("/Users/lichuxuan/Documents/RA")
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)
result <- missadapt_soft_threshold()
print(result)
summary(result)
plot(result)
```

如果你想把自己的 DR DID / TWFE 数字放进去，先不要急。请先完成 provenance audit，尤其是 `0.0008760583` 的来源、aggregation type、treatment definition 和 covariance consistency。

当前最稳妥的工作顺序是：

1. 先用默认例子确认 package 和 Shiny app 对得上。
2. 再读 `docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md` 理解每个公式。
3. 然后单独做 `/Users/lichuxuan/Documents/论文` 下的 provenance audit。
4. 审计通过后，再把 verified `YU`, `sigmaU`, `YR`, `sigmaR`, `VUR` 输入 `missadapt_soft_threshold()`。
5. 最后再把 adaptive result 用于论文、PPT 或给导师的汇报。
