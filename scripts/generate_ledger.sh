#!/usr/bin/env bash
target_dir="${1:-batches}"
maintainer_id="241008596"
high_value_limit=800

if [[ ! -d "$target_dir" ]] || ! compgen -G "$target_dir/*.csv" > /dev/null; then
  echo "ERROR: '$target_dir' does not exist or contains no .csv files" >&2
  exit 1
fi

declare -A cat_tx cat_approved cat_issues
csv_files=("$target_dir"/*.csv)
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount || [[ -n "$tx_id" ]]; do
    amount="${amount%$'\r'}"
    [[ -z "$tx_id" ]] && continue
    total_tx=$((total_tx + 1))
    cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))
    if [[ "$status" == "APPROVED" ]]; then
      approved_volume=$((approved_volume + amount))
      cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
    fi
    if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      total_issues=$((total_issues + 1))
      cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
    fi
    if (( amount > high_value_limit )); then
      high_value_tx=$((high_value_tx + 1))
    fi
  done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "- Maintainer ID: $maintainer_id"
echo "- Total Transactions: $total_tx"
echo "- Approved Volume: \$$approved_volume"
echo "- Flagged or Declined: $total_issues"
echo "- High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
echo "## Breakdown by Category"
for c in "${!cat_tx[@]}"; do echo "$c"; done | sort | while read -r c; do
  issues=${cat_issues["$c"]:-0}
  if (( issues > 0 )); then tag="[REVIEW]"; else tag="[CLEAR]"; fi
  echo "- $c: ${cat_tx[$c]} transactions (\$${cat_approved[$c]:-0} approved, $issues issues) $tag"
done
