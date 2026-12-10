#!/bin/zsh
# zellij セッション操作（_zshrc と _bashrc から source する。zsh と bash の両方で動く書き方にする）

# zs [FUZZY PATTERN] - zellij セッションを fzf で選択して接続する
#   - zellij 外: zellij attach（EXITED のセッションは復元される）
#   - zellij 内: zellij action switch-session で切り替える
#   - 候補が 1 件ならそのまま接続（--select-1）、0 件なら終了（--exit-0）
zellij-select-session() {
  local line session
  line=$(zellij list-sessions 2>/dev/null |
    fzf --ansi --query="$1" --select-1 --exit-0 \
        --header "zellij sessions  current: ${ZELLIJ_SESSION_NAME:-(none)}") || {
    [[ -z $(zellij list-sessions -s 2>/dev/null) ]] && echo "No sessions found."
    return 1
  }
  # 色コードを除いた先頭の語がセッション名（fzf --ansi でも除かれるが念のため）
  session=$(sed $'s/\e\\[[0-9;]*m//g' <<< "$line" | awk '{print $1}')
  [[ -z $session ]] && return 1

  if [[ -n $ZELLIJ ]]; then
    if [[ $session == "$ZELLIJ_SESSION_NAME" ]]; then
      echo "Already in session: $session"
      return 0
    fi
    zellij action switch-session "$session"
  else
    zellij attach "$session"
  fi
}

alias zs='zellij-select-session'

# ターミナルのペインを 1 行ずつ「id floating suppressed tab_id」の形で出す（1/0。プラグインは除く）
_zellij-terminal-panes() {
  zellij action list-panes -s -t -j 2>/dev/null | awk '
    function flag(v) { return v ~ /true/ ? 1 : 0 }
    /^    "id":/            { gsub(/[^0-9]/, "", $2); id = $2 }
    /^    "is_plugin":/     { plugin = flag($2) }
    /^    "is_floating":/   { floating = flag($2) }
    /^    "is_suppressed":/ { suppressed = flag($2) }
    /^    "tab_id":/        { gsub(/[^0-9]/, "", $2); tab = $2 }
    /^  }/                  { if (!plugin) print id, floating, suppressed, tab }
  '
}

# zstack - 今のフローティングペインを、フローティングペインを開く前にフォーカスしていたペインのスタックに加える
#   - フローティングペインの中で実行する
#   - フローティングペインを隠すとフォーカスが元のペインに戻るので、そのペインを加える先にする
#   - --replaced: prefix + a から使う。prefix + a はアクティブなフローティングペインをこの関数を動かす
#     ペインで一時的に置き換える（in_place）ので、置き換えられて隠れたペインを加える
zellij-float-to-stack() {
  if [[ -z $ZELLIJ_PANE_ID ]]; then
    echo "Not in a zellij pane."
    return 1
  fi
  local panes self float target
  panes=$(_zellij-terminal-panes)
  self=$(awk -v id="$ZELLIJ_PANE_ID" '$1 == id' <<< "$panes")
  if [[ -z $self ]]; then
    echo "Could not find this pane."
    return 1
  fi
  # 自分がフローティングでなければ対象外（--replaced では、置き換えたペインがフローティングでなかったことになる）
  if [[ $(awk '{ print $2 }' <<< "$self") != 1 ]]; then
    echo "This pane is not floating."
    return 1
  fi
  if [[ $1 == --replaced ]]; then
    # 同じタブで隠れている（suppressed）ペインが置き換えたペイン
    float=$(awk -v tab="$(awk '{ print $4 }' <<< "$self")" '$3 == 1 && $4 == tab { print $1 }' <<< "$panes")
    if [[ -z $float ]]; then
      echo "Could not find the floating pane."
      return 1
    elif [[ $(wc -l <<< "$float") -gt 1 ]]; then
      echo "More than one hidden pane. Run zstack in the pane instead."
      return 1
    fi
    float="terminal_$float"
  else
    float="terminal_$ZELLIJ_PANE_ID"
  fi

  zellij action hide-floating-panes
  # list-clients の 2 行目・2 列目が今フォーカスしているペイン（例: terminal_3）
  target=$(zellij action list-clients 2>/dev/null | awk 'NR == 2 { print $2 }')
  if [[ -z $target || $target == "$float" || $target == "terminal_$ZELLIJ_PANE_ID" ]]; then
    zellij action show-floating-panes
    echo "Could not find the pane focused before."
    return 1
  fi

  # 隠れているペインも、通常のペインに戻すと表示される
  zellij action toggle-pane-embed-or-floating --pane-id "$float"
  zellij action stack-panes -- "$target" "$float"
}

alias zstack='zellij-float-to-stack'
