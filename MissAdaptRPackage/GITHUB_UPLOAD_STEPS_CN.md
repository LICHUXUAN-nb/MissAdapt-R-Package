# 如何把这个文件夹上传到 GitHub

这个文件夹已经整理成一个自包含 R package：

```text
/Users/lichuxuan/Documents/RA/github_export/MissAdaptRPackage
```

你可以把这个文件夹作为一个新的 GitHub repository 上传。

## 方法 A：让我继续帮你 push

目标仓库地址现在是：

```text
https://github.com/LICHUXUAN-nb/MissAdapt-R-Package.git
```

当前本机情况：

```text
本地 git commit 已经做好。
remote 已经指向 LICHUXUAN-nb/MissAdapt-R-Package。
但终端没有 GitHub HTTPS credential，也没有 SSH key。
GitHub API connector 对这个 repo 没有写权限。
所以最后 push 需要你本机完成一次 GitHub 认证。
```

如果你已经准备好 GitHub Personal Access Token，可以运行：

```bash
cd /Users/lichuxuan/Documents/RA/github_export/MissAdaptRPackage
git remote remove origin 2>/dev/null || true
git remote add origin https://github.com/LICHUXUAN-nb/MissAdapt-R-Package.git
git push -u origin main
```

或者直接运行这个脚本：

```bash
cd /Users/lichuxuan/Documents/RA/github_export/MissAdaptRPackage
bash PUSH_TO_GITHUB_CN.sh
```

注意：GitHub 现在不接受账号密码作为 HTTPS password。它要求 Personal Access Token。

Token 创建位置：

```text
GitHub -> Settings -> Developer settings -> Personal access tokens
```

权限至少需要能写入这个 repo。

## 方法 B：你自己在 GitHub 网页上传

1. 打开 GitHub。
2. 点击右上角 `+`。
3. 选择 `New repository`。
4. repository 名字可以叫：

```text
MissAdaptRPackage
```

5. 不要勾选自动创建 README、`.gitignore`、license，因为这个文件夹里已经有这些文件。
6. 创建 repo 后，按 GitHub 页面给出的命令上传。

本地命令示例：

```bash
cd /Users/lichuxuan/Documents/RA/github_export/MissAdaptRPackage
git init
git add .
git commit -m "Add MissAdapt R package conversion"
git branch -M main
git remote add origin https://github.com/你的用户名/MissAdaptRPackage.git
git push -u origin main
```

## 方法 C：上传 ZIP

如果暂时不想用 git：

1. 右键压缩这个文件夹：

```text
/Users/lichuxuan/Documents/RA/github_export/MissAdaptRPackage
```

2. 把 zip 发给别人。
3. 对方解压后，在 RStudio 里运行：

```r
setwd("/path/to/MissAdaptRPackage")
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)
result <- missadapt_soft_threshold()
print(result)
summary(result)
```

## 上传后，用户怎么下载并使用

用户可以在 GitHub 页面点击：

```text
Code -> Download ZIP
```

然后解压，打开 RStudio：

```r
setwd("/Users/用户自己的路径/MissAdaptRPackage-main")
install.packages(".", repos = NULL, type = "source")
library(MissAdapt)

result <- missadapt_soft_threshold()
print(result)
summary(result)
plot(result)
```
