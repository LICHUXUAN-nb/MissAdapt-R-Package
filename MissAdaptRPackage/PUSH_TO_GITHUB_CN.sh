#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

echo "当前目录：$(pwd)"
echo "目标 GitHub 仓库：https://github.com/LICHUXUAN-nb/MissAdapt-R-Package"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "错误：当前文件夹不是 git 仓库。"
  exit 1
fi

git remote remove origin >/dev/null 2>&1 || true
git remote add origin https://github.com/LICHUXUAN-nb/MissAdapt-R-Package.git
git branch -M main

echo ""
echo "准备推送到 GitHub。"
echo "如果系统要求 Username，请输入你的 GitHub 用户名。"
echo "如果系统要求 Password，请不要输入 GitHub 登录密码；请输入 GitHub Personal Access Token。"
echo ""

git push -u origin main

echo ""
echo "完成。打开下面链接检查："
echo "https://github.com/LICHUXUAN-nb/MissAdapt-R-Package"
