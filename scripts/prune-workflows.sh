#!/usr/bin/env bash

set -Eeuo pipefail

#
# 必需环境变量
#
: "${ARTIFACT_RETENTION_DAYS:?必须设置 ARTIFACT_RETENTION_DAYS}"

#
# 可选环境变量
#
DRY_RUN="${DRY_RUN:-0}"

#
# GitHub Actions Step Summary
#
SUMMARY_FILE="${GITHUB_STEP_SUMMARY:-}"

#
# 当前仓库
#
REPO="${GITHUB_REPOSITORY:-}"

if [[ -z "$REPO" ]]; then
  echo "❌ GITHUB_REPOSITORY 未设置"
  exit 1
fi

if ! [[ "$ARTIFACT_RETENTION_DAYS" =~ ^[0-9]+$ ]]; then
  echo "❌ ARTIFACT_RETENTION_DAYS 必须是非负整数"
  exit 1
fi

if [[ "$DRY_RUN" != "0" && "$DRY_RUN" != "1" ]]; then
  echo "❌ DRY_RUN 只能是 0 或 1"
  exit 1
fi

#
# 日志函数
#
log() {
  echo -e "$1"

  if [[ -n "$SUMMARY_FILE" ]]; then
    echo -e "$1" >> "$SUMMARY_FILE"
  fi
}

#
# Header
#
log "## 🧹 Workflow 清理报告"
log ""
log "- 仓库：$REPO"
log "- 保留天数：$ARTIFACT_RETENTION_DAYS"
log "- 清理策略：删除所有失败运行 + 删除超过保留天数的运行"
log "- DRY_RUN：$DRY_RUN"
log ""

echo "----------------------------------------"
echo "📦 GitHub CLI 信息"
gh --version || true
echo "----------------------------------------"

#
# 权限检测
#
echo "🔐 检查 GitHub 登录状态..."

if ! gh auth status >/dev/null 2>&1; then
  echo "❌ GitHub CLI 未登录"
  exit 1
fi

echo "✅ GitHub CLI 已登录"

#
# 截止时间
#
cutoff_date=$(date -u -d "$ARTIFACT_RETENTION_DAYS days ago" +"%Y-%m-%dT%H:%M:%SZ")
cutoff_ts=$(date -u -d "$cutoff_date" +%s)

log "- 截止时间：\`$cutoff_date\`"
log ""

echo "----------------------------------------"
echo "📡 正在获取 workflow 运行记录..."

#
# 获取所有已完成的 workflow runs。
# failure / timed_out / startup_failure / action_required / stale
# 均视为异常运行，不受 ARTIFACT_RETENTION_DAYS 限制。
#
mapfile -t runs < <(
  gh api --paginate "repos/$REPO/actions/runs?per_page=100" \
    --jq '
      .workflow_runs[]
      | select(.status == "completed")
      | [
          .id,
          .created_at,
          (.name // "unknown"),
          (.conclusion // "unknown")
        ]
      | @tsv
    '
)

total=${#runs[@]}
echo "获取到已完成运行数：$total"
echo "----------------------------------------"

#
# 统计变量
#
keep_count=0
delete_count=0
candidate_delete_count=0
failed_run_count=0
deletion_error_count=0

#
# 输出记录
#
deleted_lines=()
kept_lines=()
failed_lines=()

#
# 遍历 workflow runs
#
for entry in "${runs[@]}"; do
  IFS=$'\t' read -r run_id created_at workflow_name conclusion <<< "$entry"
  workflow_name="${workflow_name:-unknown}"
  conclusion="${conclusion:-unknown}"

  created_ts=$(date -u -d "$created_at" +%s)

  # GitHub Actions 的异常结论。取消和跳过不视为出错。
  is_failed=false
  case "$conclusion" in
    failure|timed_out|startup_failure|action_required|stale)
      is_failed=true
      ;;
  esac

  is_expired=false
  if (( created_ts < cutoff_ts )); then
    is_expired=true
  fi

  # 异常运行无论新旧都清理；其他运行仅按保留期限清理。
  if [[ "$is_failed" == "true" || "$is_expired" == "true" ]]; then
    ((++candidate_delete_count))

    if [[ "$is_failed" == "true" ]]; then
      ((++failed_run_count))
      delete_reason="异常运行：$conclusion"
    else
      delete_reason="超过保留期限"
    fi

    echo "🗑️ 删除候选 | $run_id | $workflow_name | $conclusion | $delete_reason"

    if [[ "$DRY_RUN" == "1" ]]; then
      echo "   ↳ DRY_RUN 模式，跳过实际删除"
      deleted_lines+=("- [DRY_RUN] $run_id | $workflow_name | $conclusion | $delete_reason")
      continue
    fi

    if gh api --silent -X DELETE "repos/$REPO/actions/runs/$run_id"; then
      echo "   ✔ 删除成功：$run_id"
      ((++delete_count))
      deleted_lines+=("- $run_id | $workflow_name | $conclusion | $delete_reason")
    else
      echo "   ❌ 删除失败：$run_id"
      ((++deletion_error_count))
      failed_lines+=("- $run_id | $workflow_name | $conclusion | $delete_reason")
    fi
  else
    echo "✅ 保留 | $run_id | $workflow_name | $conclusion | $created_at"
    ((++keep_count))
    kept_lines+=("- $run_id | $workflow_name | $conclusion | $created_at")
  fi
done

echo "----------------------------------------"
echo "📊 统计结果"
echo "  总计扫描：$total"
echo "  保留数量：$keep_count"
echo "  删除候选：$candidate_delete_count"
echo "  其中异常运行：$failed_run_count"
echo "  实际删除：$delete_count"
echo "  删除失败：$deletion_error_count"

#
# Summary
#
log "## 📊 统计结果"
log ""
log "| 项目 | 数量 |"
log "|------|------|"
log "| 总计扫描 | $total |"
log "| 保留数量 | $keep_count |"
log "| 删除候选 | $candidate_delete_count |"
log "| 其中异常运行 | $failed_run_count |"
log "| 实际删除 | $delete_count |"
log "| 删除失败 | $deletion_error_count |"
log ""

if [[ "$DRY_RUN" == "1" ]]; then
  log "⚠️ 当前为 DRY_RUN 模式，未执行实际删除"
  log ""
fi

if (( candidate_delete_count > 0 )); then
  log "## 🗑️ 删除记录"
  log ""
  if [[ -n "$SUMMARY_FILE" ]]; then
    printf "%s\n" "${deleted_lines[@]}" >> "$SUMMARY_FILE"
  fi
  log ""
else
  log "ℹ️ 没有需要清理的运行记录"
  log ""
fi

if (( deletion_error_count > 0 )); then
  log "## ❌ 删除失败记录"
  log ""
  if [[ -n "$SUMMARY_FILE" ]]; then
    printf "%s\n" "${failed_lines[@]}" >> "$SUMMARY_FILE"
  fi
  log ""
fi

if (( keep_count > 0 )); then
  log "<details><summary>保留的运行记录（展开）</summary>"
  log ""
  if [[ -n "$SUMMARY_FILE" ]]; then
    printf "%s\n" "${kept_lines[@]}" >> "$SUMMARY_FILE"
  fi
  log ""
  log "</details>"
fi

log ""

if [[ "$DRY_RUN" == "1" ]]; then
  log "🧪 DRY_RUN 完成，共发现 $candidate_delete_count 个可清理 workflow（其中异常运行 $failed_run_count 个）"
else
  log "✅ 清理完成：删除 $delete_count 个 workflow（其中异常运行 $failed_run_count 个）"
fi

if (( deletion_error_count > 0 )); then
  log "❌ 清理过程中存在删除失败"
  exit 1
fi

echo "✅ 清理完成"
