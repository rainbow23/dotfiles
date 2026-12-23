-- 種類が分からないファイル（application/octet-stream）のプレビュー（yazi.toml の prepend_previewers から呼ぶ）
-- mime-ext は拡張子で種類を決めるため、_tigrc のような拡張子のないファイルはバイナリ扱いになりプレビューが出ない
-- 先頭を少し読み、NUL 文字がなければテキストとみなして code（テキスト表示）、あればバイナリとして標準の file で表示する
-- 読むのはカーソルを合わせたファイルだけ（一覧の全ファイルは読まない）
local M = {}

local function is_text(url)
	local f = io.open(tostring(url), "rb")
	if not f then return false end
	local head = f:read(4096) or ""
	f:close()
	return not head:find("\0", 1, true)
end

function M:peek(job)
	if is_text(job.file.url) then
		return require("code"):peek(job)
	end
	return require("file"):peek(job)
end

function M:seek(job)
	if is_text(job.file.url) then
		return require("code"):seek(job)
	end
	return require("file"):seek(job)
end

return M
