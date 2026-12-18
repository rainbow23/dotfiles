--- @sync entry
-- g s: Yazi を起動して最初に開いたフォルダへ戻る
-- 起動時に最初に確定した今のフォルダ（cx.active.current.cwd）を、プロセスの間だけ覚えておく（保存はしない）
--   yazi <フォルダ> で起動したときはそのフォルダ、yazi <ファイル> ならファイルがあるフォルダになる
--   （シェルの今いるフォルダではなく、Yazi が実際に開いたフォルダを記録する。Windows / yazi.nvim でも同じ）
-- 起動直後に cd が来ない場合があるため、cd / load / hover のうち最初に来たもので記録する
-- 記録できなかったときだけ環境変数 PWD に戻る

local M = {}

function M:setup()
	local st = self
	local function record()
		if st.start then return end
		st.start = tostring(cx.active.current.cwd)
	end
	ps.sub("cd", record)
	ps.sub("load", record)
	ps.sub("hover", record)
end

function M:entry()
	local start = self.start or os.getenv("PWD")
	if not start then
		return ya.notify { title = "Go start", content = "起動時のフォルダを記録できていません", timeout = 5, level = "warn" }
	end
	ya.emit("cd", { start, raw = true })
end

return M
