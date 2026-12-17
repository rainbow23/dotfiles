-- T: Zellij のフローティングペインの yazi を隠し、通常のペインで開く（yazi は終了せず裏に残る）
-- ファイルなら Neovim で開き、フォルダならそのフォルダでシェル（zellij の既定のシェル）を開く
-- ペイン名は、フォルダならそのフォルダ名、ファイルならファイルがあるフォルダ名にする
-- Windows 版 yazi の shell コマンドは sh の書き方が使えないため、シェルを通さず zellij を直接呼ぶ
-- （日本語や空白を含むパスもそのまま渡せる。mac / Git Bash 共通）
-- 新しいペインはアクティブなペインに重ねる（スタックにする。スタックに入っていればそこに加える）
--
-- 引数 here（C キー）: 新しいペインを作らず、yazi の裏でアクティブな通常のペインを使う
--   フォルダ: そのペインをフォルダへ移動する（シェルなら cd、Neovim なら :cd）
--   ファイル: ファイルがあるフォルダへ移動してファイルを開く（シェルなら cd して nvim、Neovim なら :cd して :edit）
--   どちらもペイン名を T と同じ名前に変える。シェル / Neovim 以外が動いているペインには何もしない
--
-- 引数 move（O の一覧の Move path。yazi.toml の opener から呼ぶ）: フォルダへ移動するだけ（ファイルは開かない）
--   移動先はカーソルがフォルダならそのフォルダ、ファイルならファイルがあるフォルダ
--   y（etc/alias.sh）から起動した yazi: 移動先を YAZI_MOVE_FILE に書いて終了し、起動元のシェルが cd する
--   それ以外（Zellij のフローティングペイン）: here と同じく裏のアクティブなペインを移動する

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	if not h then return nil end
	-- ファイルのときは今開いているフォルダ（= ファイルがあるフォルダ）
	local dir = h.cha.is_dir and h.url or cx.active.current.cwd
	return tostring(h.url), h.cha.is_dir, dir.name or tostring(dir), tostring(dir)
end)

-- zellij を実行して終了を待つ（待たずにプラグインを抜けると、起動途中の子プロセスが止められてしまう）
local function zellij(args)
	local child, err = Command("zellij"):arg(args):spawn()
	if not child then
		ya.notify { title = "Zellij", content = tostring(err), timeout = 5, level = "error" }
		return false
	end
	child:wait()
	return true
end

local function notify_error(msg)
	ya.notify { title = "Zellij", content = msg, timeout = 5, level = "error" }
end

-- 端末ペインの一覧（{ [id] = pane }）。pane_command は今そのペインで動いているコマンド
local function terminal_panes()
	local out, err = Command("zellij"):arg({ "action", "list-panes", "--tab", "--state", "--command", "--json" }):output()
	if not out then return nil, tostring(err) end
	local list = ya.json_decode(out.stdout)
	if type(list) ~= "table" then return nil, "list-panes の結果を読めません" end
	local panes = {}
	for _, p in ipairs(list) do
		if not p.is_plugin then panes[p.id] = p end
	end
	return panes
end

-- クライアント（Zellij に接続中の画面）が今フォーカスしているペインの id の一覧
-- list-panes の is_focused は今のフォーカスとずれることがあるため、こちらを使う
local function client_focused_ids()
	local out = Command("zellij"):arg({ "action", "list-clients" }):output()
	local ids = {}
	if not out then return ids end
	for id in out.stdout:gmatch("terminal_(%d+)") do table.insert(ids, tonumber(id)) end
	return ids
end

-- yazi を隠したあとにフォーカスが移った、yazi と同じタブの通常のペインを返す
local function active_tiled_pane(tab_id)
	local panes, err = terminal_panes()
	if not panes then return nil, err end
	for _, id in ipairs(client_focused_ids()) do
		local p = panes[id]
		if p and not p.is_floating and p.tab_id == tab_id then return p end
	end
	return nil, "アクティブなペインが見つかりません"
end

-- ペインで動いているコマンドの種類（"shell" / "nvim" / nil）
local function pane_kind(p)
	local cmd = (p.pane_command or ""):match("([^/\\]+)$") or ""
	cmd = cmd:gsub("%.exe$", ""):lower()
	if cmd == "zsh" or cmd == "bash" or cmd == "sh" or cmd == "fish" then return "shell" end
	if cmd == "nvim" or cmd == "vim" then return "nvim" end
	return nil, cmd
end

-- シェル用: 'path' の形にする（中の ' は '\'' にする）
local function sh_quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
-- Vim 用: fnameescape() に渡す '...' の形にする（中の ' は '' にする）
local function vim_str(s) return "'" .. s:gsub("'", "''") .. "'" end

-- open_file: ファイルのときにファイルも開くか（here: 開く / move: 開かない）
local function open_here(url, is_dir, name, dir, open_file)
	-- yazi 自身がフローティングペインのときだけ使える（隠すと裏の通常のペインにフォーカスが移る）
	if not os.getenv("ZELLIJ_PANE_ID") then
		return notify_error(open_file and "Zellij のフローティングペインの Yazi で使ってください"
			or "y で起動した Yazi か、Zellij のフローティングペインの Yazi で使ってください")
	end
	local panes, err = terminal_panes()
	if not panes then return notify_error(err) end
	local self = panes[tonumber(os.getenv("ZELLIJ_PANE_ID") or "")]
	if not (self and self.is_floating) then
		return notify_error(open_file and "フローティングペインの Yazi で使ってください"
			or "y で起動した Yazi か、フローティングペインの Yazi で使ってください")
	end

	if not zellij { "action", "toggle-floating-panes" } then return end
	local pane
	pane, err = active_tiled_pane(self.tab_id)
	local kind, cmd
	if pane then kind, cmd = pane_kind(pane) end
	if not kind then
		-- 使えないペインなら yazi を表示し直す
		zellij { "action", "toggle-floating-panes" }
		return notify_error(pane and ("このペインでは使えません（" .. cmd .. " が動いています）") or err)
	end

	local keys
	if kind == "shell" then
		-- Ctrl+u で入力途中の文字を消してから実行する
		keys = "\21cd -- " .. sh_quote(dir)
		if open_file and not is_dir then keys = keys .. " && nvim -- " .. sh_quote(url) end
	else
		-- Esc でノーマルモードに戻してから実行する
		keys = "\27:exe 'cd' fnameescape(" .. vim_str(dir) .. ")"
		if open_file and not is_dir then keys = keys .. " | exe 'edit' fnameescape(" .. vim_str(url) .. ")" end
	end

	local target = "terminal_" .. pane.id
	zellij { "action", "rename-pane", "--pane-id", target, name }
	zellij { "action", "write-chars", "--pane-id", target, keys .. "\r" }
end

-- y から起動した yazi: 移動先を書き込んで終了する（起動元のシェルが cd する）
local function move_shell(dir)
	local f, err = io.open(os.getenv("YAZI_MOVE_FILE"), "w")
	if not f then return notify_error(tostring(err)) end
	f:write(dir)
	f:close()
	ya.emit("quit", {})
end

return {
	entry = function(_, job)
		local url, is_dir, name, dir = hovered()
		if not url then return end

		if job.args[1] == "here" then
			return open_here(url, is_dir, name, dir, true)
		end
		if job.args[1] == "move" then
			if os.getenv("YAZI_MOVE_FILE") then return move_shell(dir) end
			return open_here(url, is_dir, name, dir, false)
		end

		if not zellij { "action", "toggle-floating-panes" } then return end
		local args
		if is_dir then
			args = { "action", "new-pane", "--name", name, "--cwd", url }
		else
			args = { "run", "--name", name, "--close-on-exit" }
		end
		table.insert(args, "--stacked")
		if not is_dir then
			table.insert(args, "--")
			table.insert(args, "nvim")
			table.insert(args, url)
		end
		zellij(args)
	end,
}
