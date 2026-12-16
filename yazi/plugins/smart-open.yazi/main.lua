-- Enter: Office・PDF・画像などは既定アプリで開き、yazi は終了せずそのまま残る
-- それ以外（テキスト・フォルダなど）は nvim（$EDITOR）で開く
--   yazi.toml の開き方の並びは O の一覧用に Reveal が先頭なので、標準の open に任せず直接 nvim を開く
--   yazi.nvim の中（$NVIM あり）では標準の open（選んだファイルを nvim 側に返す）
-- 引数 default: 拡張子に関係なく既定アプリで開く（yazi.toml の Windows 用 Open から呼ぶ）
-- 引数 enter  : フォルダなら中に入り、ファイルなら上と同じ開き方で開く（l キー）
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

local function open_default(url)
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
end

local function open_editor()
	if os.getenv("NVIM") then
		return ya.emit("open", {})
	end
	local cmd = ya.target_family() == "windows" and "nvim %s" or "${EDITOR:-nvim} %s"
	ya.emit("shell", { cmd, block = true })
end

return {
	entry = function(_, job)
		local url, is_dir = hovered()
		if not url then return end
		if job.args[1] == "default" then
			return open_default(url)
		end
		-- 引数 enter（l キー）: フォルダなら中に入り、ファイルなら Enter と同じ開き方で開く
		if job.args[1] == "enter" and is_dir then
			return ya.emit("enter", {})
		end
		local ext = (url:match("%.([^./\\]+)$") or ""):lower()
		if is_dir or not external_exts[ext] then
			return open_editor()
		end
		open_default(url)
	end,
}
