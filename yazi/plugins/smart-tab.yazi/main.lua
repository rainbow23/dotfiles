--- @sync entry
-- t t: カーソルがフォルダならそのフォルダ、それ以外なら今のフォルダで新しいタブを作る（公式 Tips の Smart tab）
return {
	entry = function()
		local h = cx.active.current.hovered
		ya.emit("tab_create", h and h.cha.is_dir and { h.url } or { current = true })
	end,
}
