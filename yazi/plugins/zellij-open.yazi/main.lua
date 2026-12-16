-- T: Zellij のフローティングペインの yazi を隠し、通常のペインで開く（yazi は終了せず裏に残る）
-- ファイルなら Neovim で開き、フォルダならそのフォルダでシェル（zellij の既定のシェル）を開く
-- ペイン名は、フォルダならそのフォルダ名、ファイルならファイルがあるフォルダ名にする
-- Windows 版 yazi の shell コマンドは sh の書き方が使えないため、シェルを通さず zellij を直接呼ぶ
-- （日本語や空白を含むパスもそのまま渡せる。mac / Git Bash 共通）

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	if not h then return nil end
	-- ファイルのときは今開いているフォルダ（= ファイルがあるフォルダ）の名前
	local dir = h.cha.is_dir and h.url or cx.active.current.cwd
	return tostring(h.url), h.cha.is_dir, dir.name or tostring(dir)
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

return {
	entry = function()
		local url, is_dir, name = hovered()
		if not url then return end

		if not zellij { "action", "toggle-floating-panes" } then return end
		if is_dir then
			zellij { "action", "new-pane", "--name", name, "--cwd", url }
		else
			zellij { "run", "--name", name, "--close-on-exit", "--", "nvim", url }
		end
	end,
}
