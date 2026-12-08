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

# 今のタブのフローティングペイン（ターミナルのみ）の id を 1 行ずつ出す
_zellij-floating-pane-ids() {
  zellij action list-panes -s -j 2>/dev/null | awk '
    /^    "id":/       { gsub(/[^0-9]/, "", $2); id = $2 }
    /"is_plugin":/   { plugin = ($2 ~ /true/) }
    /"is_floating":/ { if (!plugin && $2 ~ /true/) print id }
  '
}

# zstack - 今のフローティングペインを、フローティングペインを開く前にフォーカスしていたペインのスタックに加える
#   - フローティングペインの中で実行する
#   - フローティングペインを隠すとフォーカスが元のペインに戻るので、そのペインを加える先にする
#   - --other: 自分以外のフローティングペイン（1 つだけのとき）を加える。prefix + f から使う
zellij-float-to-stack() {
  if [[ -z $ZELLIJ_PANE_ID ]]; then
    echo "Not in a zellij pane."
    return 1
  fi
  local ids float target
  ids=$(_zellij-floating-pane-ids)
  if [[ $1 == --other ]]; then
    ids=$(grep -vx "$ZELLIJ_PANE_ID" <<< "$ids")
    if [[ -z $ids ]]; then
      echo "No floating pane."
      return 1
    elif [[ $(wc -l <<< "$ids") -gt 1 ]]; then
      echo "More than one floating pane. Run zstack in the pane instead."
      return 1
    fi
    float="terminal_$ids"
  else
    if ! grep -qx "$ZELLIJ_PANE_ID" <<< "$ids"; then
      echo "This pane is not floating."
      return 1
    fi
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

  zellij action toggle-pane-embed-or-floating --pane-id "$float"
  zellij action stack-panes -- "$target" "$float"
}

alias zstack='zellij-float-to-stack'
