# MissAdapt R Package 本地使用指南

这个文件夹是一个可以直接下载到本地使用的 R package。它把 MissAdapt Shiny app 里的 adaptive soft-threshold calculator 拆成普通 R 函数，方便在 R / RStudio 里运行、检查和复现。

## 1. 这个 package 做什么

这个 package 的主函数是：

```r
missadapt_soft_threshold()
```

它会根据以下输入：

- `YU`：unrestricted estimate
- `sigmaU`：`YU` 的 standard error
- `YR`：restricted estimate
- `sigmaR`：`YR` 的 standard error
- `VUR`：`YU` 和 `YR` 的 covariance
- `B_FLCI`：FLCI 的 bias bound

返回：

- adaptive soft-threshold estimate
- Shiny-style summary table
- explanation text
- risk curve data
- FLCI
- best / worst coverage

默认例子的输出应当是：

```text
Adaptive soft-threshold estimate: 0.36
Threshold: 0.64
FLCI: [0.11,0.61]
Best/Worst coverage: 97% / 89%
```

## 2. 重要边界

请先读这一段，避免误用。

1. 当前 package 复现的是 Shiny app 中的 **adaptive soft-threshold estimator**。
2. 当前 package 没有把论文里的 fully nonlinear adaptive estimator 静默实现成最终 point estimate。
3. `lookup_nonlinear_regret()` 只用于查 fully nonlinear estimator 的 regret benchmark，不改变最终 estimate。
4. lookup tables 来自本仓库的 `shiny/grid.R` 和 `inst/extdata/shiny-grid.R`。
5. 本 package 不使用 Zenodo 作为 source of truth。
6. 如果你要输入自己的实证数值，例如 `YU = 0.0008760583`，必须先确认这个数值的来源、aggregation type、standard error 和 covariance 是否一致。

## 3. 从 GitHub 下载到本地

### 方法 A：下载 ZIP，适合新手

1. 打开 GitHub 仓库页面。
2. 点击绿色按钮 **Code**。
3. 点击 **Download ZIP**。
4. 解压 ZIP 文件。
5. 记住解压后的文件夹路径，例如：

```text
/Users/你的用户名/Downloads/MissAdaptRPackage-main
```

后面在 R 里需要把工作目录设到这个文件夹。

### 方法 B：用 git clone

如果你会用 Terminal，可以运行：

```bash
cd ~/Downloads
git clone https://github.com/YOUR_USER/YOUR_REPO.git
cd YOUR_REPO
```

把 `YOUR_USER/YOUR_REPO` 换成真实 GitHub 仓库地址。

## 4. 在 R / RStudio 里本地安装

打开 RStudio，然后运行：

```r
setwd("/Users/你的用户名/Downloads/MissAdaptRPackage-main")
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)
```

注意：`setwd()` 里面要换成你电脑上真实的文件夹路径。

如果你是用 `git clone` 下载的，就把路径换成 clone 后的 repo 路径。

## 5. 运行默认 Shiny app 例子

```r
result <- missadapt_soft_threshold()
print(result)
summary(result)
```

你应该看到类似：

```text
MissAdapt soft-threshold result
  Adaptive soft-threshold estimate: 0.36
  Threshold: 0.64
  FLCI: [0.11,0.61]
  Best/Worst coverage: 97% / 89%
```

查看 Shiny app 表格对应内容：

```r
result$summary_table
```

查看解释文字：

```r
result$explanation
```

查看 FLCI：

```r
result$flci
```

查看 coverage：

```r
result$coverage
```

查看 risk plot data：

```r
head(result$risk_curve_data)
```

画 risk plot：

```r
plot(result)
```

## 6. 输入自己的数值

如果你已经有自己的 `YU`、`sigmaU`、`YR`、`sigmaR`、`VUR`，可以这样：

```r
result_empirical <- missadapt_soft_threshold(
  YU = 0.43,
  sigmaU = 0.14,
  YR = 0.26,
  sigmaR = 0.09,
  VUR = 0.09^2,
  B_FLCI = 1
)

print(result_empirical)
result_empirical$summary_table
plot(result_empirical)
```

把上面的数字换成你自己的实证数值即可。

## 7. 如果不知道 `VUR` 是什么

`VUR` 是 covariance：

```text
VUR = Cov(YU, YR)
```

如果你知道 correlation `rho = Corr(YU, YR)`，可以计算：

```r
VUR <- rho * sigmaU * sigmaR
```

如果你暂时使用 Shiny 默认假设：

```r
VUR <- sigmaR^2
```

但正式实证分析中，最好通过 bootstrap 或同一估计流程计算 covariance。

## 8. 检查 package 是否正常

在 Terminal 中运行：

```bash
cd /path/to/your/MissAdaptRPackage
R CMD check .
```

如果只是想在 R 里快速检查：

```r
library(MissAdapt)
result <- missadapt_soft_threshold()
stopifnot(round(result$estimates$adaptive_st_display, 2) == 0.36)
```

## 9. 重要文档

本仓库里的详细中文文档：

```text
docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md
docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.docx
docs/final_summary_for_gpt_and_r_use_cn.md
```

如果你是第一次使用，建议阅读顺序：

1. 先读当前 `README.md`。
2. 再读 `docs/final_summary_for_gpt_and_r_use_cn.md`。
3. 最后读 `docs/MissAdapt_Shiny_to_RPackage_Beginner_Guide.md`，里面有每个函数和公式的详细解释。

## 10. 文件结构

```text
DESCRIPTION
NAMESPACE
R/
inst/extdata/
man/
shiny/
tests/
docs/
```

其中：

- `R/missadapt-soft-threshold.R`：核心 R 函数。
- `shiny/app.R`：原 Shiny app 源代码快照。
- `shiny/grid.R`：原 Shiny lookup tables。
- `inst/extdata/shiny-grid.R`：package 内部 lookup table。
- `tests/`：验证默认结果和 Shiny 公式一致。
- `docs/`：中文解释文档。

## 11. 给后续 GPT 的一句话

如果你把这个仓库交给 GPT，请告诉它：

```text
This repository is a local R package conversion of the MissAdapt Shiny app. The source of truth is shiny/app.R and shiny/grid.R. Do not use Zenodo or external replication files unless explicitly approved. The main user-facing function is missadapt_soft_threshold(). The package implements the Shiny app's adaptive soft-threshold estimator, not a fully nonlinear point estimator.
```

