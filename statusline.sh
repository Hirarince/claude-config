#!/usr/bin/env bash
# Claude Code status line (3 lines)
#   1: cwd / branch / diff lines
#   2: context bar / model + effort
#   3: 5h / 7d rate limits
input=$(cat)

# ダークテーマで読みやすい明るめの色（256色）
RESET=$'\033[0m'
GRAY=$'\033[38;5;245m'
CYAN=$'\033[38;5;87m'
SKY=$'\033[38;5;117m'
PINK=$'\033[38;5;213m'
GREEN=$'\033[38;5;120m'
YELLOW=$'\033[38;5;228m'
RED=$'\033[38;5;210m'

pct_color() {
  local p=${1%.*}
  if [ "$p" -ge 80 ]; then printf '%s' "$RED"
  elif [ "$p" -ge 50 ]; then printf '%s' "$YELLOW"
  else printf '%s' "$GREEN"; fi
}
fmt_pct() { local p; p=$(printf '%.0f' "$1"); printf '%s%3s%%%s' "$(pct_color "$p")" "$p" "$RESET"; }
bar() {
  local p width=10 filled i s=""
  p=$(printf '%.0f' "$1")
  filled=$(( (p * width + 50) / 100 )); [ "$filled" -gt "$width" ] && filled=$width
  s+="$(pct_color "$p")"
  for ((i=0; i<filled; i++)); do s+="█"; done
  s+="$GRAY"
  for ((i=filled; i<width; i++)); do s+="░"; done
  printf '%s%s' "$s" "$RESET"
}
human() { local n=${1%.*}; if [ "$n" -ge 1000000 ] && [ $((n % 1000000)) -eq 0 ]; then printf '%dM' $((n / 1000000)); elif [ "$n" -ge 1000 ]; then printf '%dk' $(( (n + 500) / 1000 )); else printf '%d' "$n"; fi; }
# resets_at（epoch 秒 or ISO8601）→ 残り時間
until_reset() {
  local r=$1 t now d
  [ -z "$r" ] && return
  if [[ "$r" =~ ^[0-9]+$ ]]; then t=$r; else t=$(date -d "$r" +%s 2>/dev/null) || return; fi
  now=$(date +%s); d=$(( t - now )); [ "$d" -lt 0 ] && d=0
  if [ "$d" -ge 86400 ]; then printf '%dd%dh' $((d/86400)) $((d%86400/3600))
  else printf '%dh%02dm' $((d/3600)) $((d%3600/60)); fi
}
j() { jq -r "$1 // empty" <<<"$input"; }

SEP="${GRAY} | ${RESET}"

# ---- 1行目: 場所 ----
dir=$(j '.workspace.current_dir // .cwd')
line1="📁 ${SKY}${dir/#$HOME/\~}${RESET}"
if git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
  branch=$(git -C "$dir" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
    || git -C "$dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  line1+="${SEP}${PINK}⎇ ${branch:-?}${RESET}"
  read -r add del < <(git -C "$dir" --no-optional-locks diff HEAD --numstat 2>/dev/null \
    | awk '{a+=$1; d+=$2} END{printf "%d %d", a, d}')
  line1+="${SEP}${GREEN}+${add:-0}${RESET} ${RED}-${del:-0}${RESET}"
else
  # git 外ではこのセッションで Claude が編集した行数を表示
  add=$(j '.cost.total_lines_added'); del=$(j '.cost.total_lines_removed')
  line1+="${SEP}${GRAY}(git なし)${RESET}${SEP}${GREEN}+${add:-0}${RESET} ${RED}-${del:-0}${RESET} ${GRAY}session${RESET}"
fi

# ---- 2行目: 思考リソース ----
ctx=$(j '.context_window.used_percentage')
size=$(j '.context_window.context_window_size')
if [ -n "$ctx" ]; then
  line2="🧠 ctx $(bar "$ctx") $(fmt_pct "$ctx")"
  # 使用量: 直近リクエストの入力トークン合計（なければ % から概算）
  used=$(jq -r '.context_window.current_usage // empty
    | (.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0)' <<<"$input")
  if [ -z "$used" ] || [ "$used" = 0 ]; then
    [ -n "$size" ] && used=$(awk -v p="$ctx" -v s="$size" 'BEGIN{printf "%d", p*s/100}')
  fi
  if [ -n "$used" ] && [ -n "$size" ]; then
    line2+=" ${GRAY}$(human "$used")/$(human "$size")${RESET}"
  elif [ -n "$used" ]; then
    line2+=" ${GRAY}$(human "$used")${RESET}"
  fi
else
  line2="🧠 ctx ${GRAY}░░░░░░░░░░   -${RESET}"
fi
model=$(j '.model.display_name')
effort=$(j '.effort.level // .effort // .model.effort // .reasoning_effort')
[ -z "$effort" ] && effort=${CLAUDE_CODE_EFFORT_LEVEL:-$(jq -r '.effortLevel // empty' ~/.claude/settings.json 2>/dev/null)}
line2+="${SEP}${CYAN}${model:-?}${RESET}"
[ -n "$effort" ] && line2+=" ${GRAY}·${RESET} ${YELLOW}${effort}${RESET}"

# ---- 3行目: 利用枠 ----
limit_part() {
  local label=$1 key=$2 p r
  p=$(j ".rate_limits.${key}.used_percentage")
  if [ -z "$p" ]; then printf '%s %s░░░░░░░░░░   -%s' "$label" "$GRAY" "$RESET"; return; fi
  r=$(until_reset "$(j ".rate_limits.${key}.resets_at")")
  printf '%s %s %s' "$label" "$(bar "$p")" "$(fmt_pct "$p")"
  [ -n "$r" ] && printf ' %s↻ %s%s' "$GRAY" "$r" "$RESET"
}
# 2行目と開始位置を揃える: 幅2の絵文字 + 空白 + 3文字ラベル
line3="⏳ $(limit_part '5h ' five_hour)${SEP}$(limit_part 7d seven_day)"

printf '%s\n%s\n%s\n' "$line1" "$line2" "$line3"
