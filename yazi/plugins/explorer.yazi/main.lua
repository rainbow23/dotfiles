-- カーソルのファイルがあるフォルダをファイルマネージャーで開く（E キー / Windows の Reveal から呼ぶ）
-- Windows: explorer にフォルダを渡す。Git Bash から起動した yazi はパスが C:/... の / 区切りになり、
--          explorer は / 区切りを読めずにドキュメントフォルダを開いてしまうため \ に変換して渡す。
--          シェル（cmd）を通さず直接起動するので、日本語や空白を含むパスもそのまま渡せる
-- macOS  : Finder でカーソルのファイルを選択した状態で開く（open -R）

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	if h then
		return tostring(h.url), tostring(h.url.parent or cx.active.current.cwd)
	end
	local cwd = tostring(cx.active.current.cwd)
	return cwd, cwd
end)

return {
	entry = function()
		local file, dir = hovered()
		local child, err
		if ya.target_family() == "windows" then
			child, err = Command("explorer"):arg((dir:gsub("/", "\\"))):spawn()
		else
			child, err = Command("open"):arg({ "-R", file }):spawn()
		end
		if not child then
			return ya.notify { title = "Explorer", content = tostring(err), timeout = 5, level = "error" }
		end
		-- 終了を待つ（待たずにプラグインを抜けると、起動途中の子プロセスが止められてしまう）
		-- explorer / open はウィンドウを開くとすぐ終わるので yazi は止まらない
		child:wait()
	end,
}
