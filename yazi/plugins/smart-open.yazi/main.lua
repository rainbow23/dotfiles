-- Enter: Office・PDF・画像などは既定アプリで開き、yazi は終了せずそのまま残る
-- それ以外（テキスト・フォルダなど）は標準の open（yazi.nvim では nvim で開く、単体の yazi では $EDITOR）
-- Windows: explorer.exe にファイルを渡すと関連付けられたアプリで開く。Git Bash から起動した yazi は
--          パスが C:/... の / 区切りになり explorer が読めないため \ に変換して渡す（cmd を通さない）
-- macOS  : open で既定アプリを開く

-- 既定アプリで開く拡張子（nvim/lua/plugins/yazi.lua の external_exts と合わせる）
local external_exts = {
	xlsx = true, xlsm = true, xls = true,
	docx = true, doc = true, pptx = true, ppt = true,
	pdf = true,
	png = true, jpg = true, jpeg = true, gif = true, bmp = true,
	zip = true, ["7z"] = true,
}

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	if not h then return nil end
	return tostring(h.url), h.cha.is_dir
end)

return {
	entry = function()
		local url, is_dir = hovered()
		local ext = url and (url:match("%.([^./\\]+)$") or ""):lower() or ""
		if not url or is_dir or not external_exts[ext] then
			return ya.emit("open", {})
		end

		local child, err
		if ya.target_family() == "windows" then
			child, err = Command("explorer"):arg((url:gsub("/", "\\"))):spawn()
		else
			child, err = Command("open"):arg(url):spawn()
		end
		if not child then
			return ya.notify { title = "Open", content = tostring(err), timeout = 5, level = "error" }
		end
		-- 終了を待つ（待たずに抜けると起動途中の子プロセスが止められる）。explorer / open はすぐ終わる
		child:wait()
	end,
}
