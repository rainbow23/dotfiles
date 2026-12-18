-- Z: zoxide の履歴から選んで移動する。候補はホームフォルダを ~ にした短い表示にする
-- 標準の zoxide プラグイン（Yazi 同梱）には表示を変える設定がないため、同じ流れで自作している
--   zoxide query -l で候補を取り、ホームの部分を ~ に置き換えて fzf に渡す
--   選んだ候補は ~ を元のホームに戻して cd する（ホーム外のパスはそのまま）
--   今のフォルダは候補から除く。fzf のオプションは標準のプラグインとほぼ同じ
--   zoxide の履歴の更新は init.lua の require("zoxide"):setup { update_db = true } が cd のたびに行う

local get_cwd = ya.sync(function() return tostring(cx.active.current.cwd) end)

local is_windows = ya.target_family() == "windows"

local function home_dir()
	local home = is_windows and os.getenv("USERPROFILE") or os.getenv("HOME")
	if not home or home == "" then return nil end
	return (home:gsub("[/\\]+$", ""))
end

-- ホームの直下（またはホームそのもの）なら ~ に置き換える。Windows は大文字小文字を区別しない
local function shorten(path, home)
	if not home then return path end
	local head = path:sub(1, #home)
	local same = is_windows and head:lower() == home:lower() or head == home
	if not same then return path end
	local rest = path:sub(#home + 1)
	if rest == "" or rest:match("^[/\\]") then return "~" .. rest end
	return path
end

local function expand(path, home)
	if home and (path == "~" or path:match("^~[/\\]")) then return home .. path:sub(2) end
	return path
end

local function notify_error(msg)
	ya.notify { title = "Zoxide", content = msg, timeout = 5, level = "error" }
end

local function fzf_args()
	local args = {
		"--exact", "--no-sort",
		"--bind=ctrl-z:ignore,btab:up,tab:down",
		"--cycle", "--keep-right",
		"--layout=reverse", "--height=100%", "--border", "--info=inline",
		"--tabstop=1", "--exit-0",
	}
	if not is_windows then
		-- プレビュー: 候補の ~ をホームに戻してから中身を一覧する
		args[#args + 1] = "--preview-window=down,30%,sharp"
		args[#args + 1] = [[--preview=p={}; case "$p" in "~"*) p="$HOME${p#\~}";; esac; command -p ls -Cp "$p"]]
	end
	return args
end

return {
	entry = function()
		local cwd = get_cwd()
		local home = home_dir()

		local out, err = Command("zoxide"):arg({ "query", "-l", "--exclude", cwd }):output()
		if not out then return notify_error("zoxide を起動できません: " .. tostring(err)) end
		local lines = {}
		for line in out.stdout:gmatch("[^\r\n]+") do lines[#lines + 1] = shorten(line, home) end
		if #lines == 0 then return notify_error("zoxide の履歴がありません") end

		local permit = ui.hide()
		local child, spawn_err = Command("fzf")
			:arg(fzf_args())
			:env("SHELL", "sh")
			:stdin(Command.PIPED)
			:stdout(Command.PIPED)
			:stderr(Command.INHERIT)
			:spawn()
		if not child then
			permit:drop()
			return notify_error("fzf を起動できません: " .. tostring(spawn_err))
		end
		child:write_all(table.concat(lines, "\n") .. "\n")
		child:flush()
		local output = child:wait_with_output()
		permit:drop()

		-- Esc などで取り消したとき（終了コード 130）は何もしない
		if not output or not output.status.success then return end
		local target = output.stdout:gsub("[\r\n]+$", "")
		if target == "" then return end
		ya.emit("cd", { expand(target, home), raw = true })
	end,
}
