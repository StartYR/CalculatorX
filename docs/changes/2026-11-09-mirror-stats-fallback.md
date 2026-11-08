# 镜像同步在 Actions 内生成统计卡片

- 状态：已完成实现与本地验证
- 类型：修复
- 分支：`main`
- 完成日期：2026-11-09

## 变更摘要

公共统计卡片服务的 Vercel 部署暂停，导致镜像同步无法取得正常卡片。工作流改为在 GitHub Actions 内调用卡片生成器，直接获取 GitHub 仓库数据并生成 SVG；生成或校验失败时使用静态备用卡片继续同步。

## 行为变化

- 不再请求 `github-readme-stats.vercel.app`，也不需要部署独立的卡片服务。
- 使用 `stats-organization/github-readme-stats-action` 的 `pin` 卡片，保留透明主题、仓库所有者和单行描述设置；数据随镜像同步运行更新。
- Action 固定到完整提交 SHA，使用其 lockfile 锁定的 core 2.2.0 依赖；设置 `fail_on_error`，避免把错误卡片当作成功结果。
- 云端使用内置 `github.token`，GitHub 权限维持 `contents: read`，无需额外配置 PAT。
- 仅生成步骤允许失败并设有 3 分钟时限。生成结果先写入 `github-stats.generated.svg`，成功且通过大小、XML、仓库名称和错误信息校验后才写入正式卡片路径，随后删除中间文件。
- 生成失败、文件缺失或校验失败时输出警告，使用注明统计暂不可用且不展示统计数值的静态备用卡片。
- README 的 GitHub 主仓库链接和 `docs/image/github-stats.svg` 路径保持有效。卡片只进入镜像专属提交，不向 GitHub 增加卡片更新提交。
- README 标记校验、文件写入、镜像提交与推送错误仍会使工作流失败。

## 验证

- YAML 解析、全部 6 个 Bash 步骤语法检查、内嵌 Python 语法检查与 `git diff --check` 通过。
- 本地运行固定版本 Action，使用相同输入和锁定依赖，从真实 GitHub 数据生成 5243 字节的 CalculatorX SVG；卡片的 Star、Fork 和语言值与 GitHub API 一致。
- 使用无效令牌运行真实生成器，确认返回失败且不写入错误卡片。
- 14 个隔离场景通过：真实生成的 SVG、生成失败、失败后残留有效 SVG、超时、成功但文件缺失、HTML、损坏 XML、服务错误 SVG、其他仓库卡片、空文件、超大文件、README 标记缺失、嵌套注释、LF 换行。
- 确认中间文件被删除、README 标记外内容不变、镜像提交只包含 README 和正式卡片、父节点为源 main、其他分支和标签完整、源仓库不变、镜像工作区干净。
- 使用两个本地裸仓库执行后续推送步骤，确认目标 main 指向镜像提交。
- 本地真实生成使用 GitHub CLI 登录凭据，云端使用内置令牌；线上令牌及镜像推送结果见 [GitHub Actions 运行记录](https://github.com/StartYR/CalculatorX/actions/workflows/sync-mirrors.yml)。未运行应用构建。

## 主要文件

- [镜像同步工作流](../../.github/workflows/sync-mirrors.yml)

## 发布说明素材

仓库统计卡片改为在 GitHub Actions 内生成，避免依赖公共 Vercel 实例；生成失败时显示静态备用卡片并继续镜像同步。
