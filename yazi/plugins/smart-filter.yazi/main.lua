--- @since 25.12.29
-- yazi-rs/plugins の smart-filter（rev bebf713）を写して変更したもの（ya pkg の管理から外している）
-- 変更点: Enter でファイルを開くときは標準の open ではなく smart-open（通常の Enter と同じ開き方）を使う
--   標準の open は yazi.toml の開き方の先頭（O の一覧用に Reveal）で開いてしまうため

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	if not h then
		return {}
	end

	return {
		url = h.url,
		is_dir = h.cha.is_dir,
		unique = #cx.active.current.files == 1,
	}
end)

local function prompt()
	return ya.input {
		title = "Smart filter:",
		pos = { "top-center", y = 2, w = 50 },
		realtime = true,
		debounce = 0.1,
	}
end

local function entry()
	local input = prompt()

	while true do
		local value, event = input:recv()
		if event ~= 1 and event ~= 3 then
			ya.emit("escape", { filter = true })
			break
		end

		ya.emit("filter_do", { value, smart = true })

		local h = hovered()
		if h.unique and h.is_dir then
			ya.emit("escape", { filter = true })
			ya.emit("enter", {})
			input = prompt()
		elseif event == 1 then
			if h.is_dir then
				ya.emit("escape", { filter = true })
				ya.emit("enter", { h.url })
			else
				-- 絞り込みを解除するとカーソルが別のファイルに移るため、絞り込んだまま smart-open で開いてから解除する
				require("smart-open"):entry({ args = {} })
				ya.emit("escape", { filter = true })
			end
			break
		end
	end
end

return { entry = entry }
