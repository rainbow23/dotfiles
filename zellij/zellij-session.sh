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

# ターミナルのペインを 1 行ずつ「id floating suppressed tab_id x y columns rows focused」の形で出す（1/0。プラグインは除く）
_zellij-terminal-panes() {
  zellij action list-panes -s -t -j 2>/dev/null | awk '
    function flag(v) { return v ~ /true/ ? 1 : 0 }
    function num(v) { gsub(/[^0-9]/, "", v); return v }
    /^    "id":/            { id = num($2) }
    /^    "is_plugin":/     { plugin = flag($2) }
    /^    "is_floating":/   { floating = flag($2) }
    /^    "is_suppressed":/ { suppressed = flag($2) }
    /^    "is_focused":/    { focused = flag($2) }
    /^    "tab_id":/        { tab = num($2) }
    /^    "pane_x":/        { x = num($2) }
    /^    "pane_y":/        { y = num($2) }
    /^    "pane_columns":/  { cols = num($2) }
    /^    "pane_rows":/     { rows = num($2) }
    /^  }/                  { if (!plugin) print id, floating, suppressed, tab, x, y, cols, rows, focused }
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

# zellij-float-max - Alt+d から使う。アクティブなペインを大きく表示する / 元に戻す
#   - フローティングペイン: 画面の 90%（中央）にする。もう一度押すと元の位置・大きさに戻す
#   - 通常のペイン: 全画面にする / 元に戻す（Zellij 標準の ToggleFocusFullscreen と同じ）
#   - Alt+d はこの関数を動かすペインを in_place で開く。アクティブなペインはこのペインで一時的に置き換えられるので、
#     隠れたペイン（suppressed）を対象にする（zstack --replaced と同じ探し方）。隠れたペインは is_floating が
#     false になるため、フローティングかどうかは置き換えたこのペインで判定する
#   - タブに通常のペインが 1 つだけのときなどは置き換えにならず、このペインがフローティングで開く。そのときは
#     隠れたペインがないので、同じタブでフォーカスしている通常のペインを対象にする
#   - 元の位置・大きさは一時ファイルに覚えておく（90% にしたあとでマウスで動かしても、戻すと 90% にする前に戻る）
zellij-float-max() {
  local panes self target id state
  panes=$(_zellij-terminal-panes)
  self=$(awk -v id="$ZELLIJ_PANE_ID" '$1 == id' <<< "$panes")
  [[ -z $self ]] && return 1
  local tab floating replaced=1
  tab=$(awk '{ print $4 }' <<< "$self")
  floating=$(awk '{ print $2 }' <<< "$self")
  target=$(awk -v tab="$tab" '$3 == 1 && $4 == tab' <<< "$panes")
  if [[ -z $target ]]; then
    replaced=0 floating=0
    target=$(awk -v tab="$tab" '$2 == 0 && $3 == 0 && $4 == tab && $9 == 1' <<< "$panes")
  fi
  if [[ -z $target || $(wc -l <<< "$target") -gt 1 ]]; then
    echo "Could not find the pane to resize."
    return 1
  fi
  id=$(awk '{ print $1 }' <<< "$target")

  if [[ $floating == 0 ]]; then
    if [[ $replaced == 1 ]]; then
      # 隠れたペインを全画面にしても、このペインが閉じて元のペインに戻ると解除される。
      # このペインの全画面の状態は元のペインに引き継がれるので、このペインを切り替える
      zellij action toggle-fullscreen --pane-id "terminal_$ZELLIJ_PANE_ID"
    else
      # このペインを開いたときに表示されたフローティングペインを隠し、押す前の状態に戻してから切り替える
      zellij action hide-floating-panes
      zellij action toggle-fullscreen --pane-id "terminal_$id"
    fi
    return
  fi

  state="${TMPDIR:-/tmp}/zellij-float-max-${ZELLIJ_SESSION_NAME}-$id"
  local x y w h
  if [[ -f $state ]]; then
    read -r x y w h < "$state"
    rm -f -- "$state"
  else
    awk '{ print $5, $6, $7, $8 }' <<< "$target" > "$state"
    x=5% y=5% w=90% h=90%
  fi
  # 置き換えたペインが閉じたとき元のペインがどちらの大きさで戻っても同じになるよう、両方を変える
  local p
  for p in "$id" "$ZELLIJ_PANE_ID"; do
    zellij action change-floating-pane-coordinates --pane-id "terminal_$p" --x "$x" --y "$y" --width "$w" --height "$h"
  done
}
