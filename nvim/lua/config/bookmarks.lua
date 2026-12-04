-- bookmarks.nvim 設定（プラグインロード後に require すること）
-- ロード前に必要なモンキーパッチは plugins/bookmarks.lua の init（rc.patches.bookmarks）で適用
require('bookmarks').setup({})
local autocmds = require('bookmarks.autocmds')
local map      = vim.keymap.set
local function refresh()
  autocmds.refresh_buffer(vim.api.nvim_get_current_buf())
end
map('n', 'mm', function()
  local bufnr = vim.api.nvim_get_current_buf()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local list = autocmds.get_buffer_bookmarks(bufnr)
  local is_bookmarked = false
  if list then
    for _, bm in ipairs(list.items) do
      if bm.line == line then
        is_bookmarked = true
        break
      end
    end
  end
  if is_bookmarked then
    require('bookmarks.commands').remove_bookmark()
  else
    require('bookmarks.commands').add_bookmark()
  end
  refresh()
end, { desc = 'Bookmark toggle' })
map('n', 'mc', function()
  require('bookmarks.commands').remove_bookmark()
  refresh()
end, { desc = 'Bookmark remove' })

-- mn / mp: 今のバッファのブックマークとメモ（表示中のもの）を対象に次/前の行へ移動する
local function marked_lines(bufnr)
  local set = {}
  local list = autocmds.get_buffer_bookmarks(bufnr)
  for _, bm in ipairs(list and list.items or {}) do set[bm.line] = true end
  for _, l in ipairs(require('rc.memo').memo_lines(bufnr)) do set[l] = true end
  local lines = vim.tbl_keys(set)
  table.sort(lines)
  return lines
end
local function jump_mark(dir)
  local bufnr = vim.api.nvim_get_current_buf()
  local cur   = vim.api.nvim_win_get_cursor(0)[1]
  local lines = marked_lines(bufnr)
  if #lines == 0 then
    return vim.notify('No bookmarks / memos in file', vim.log.levels.INFO)
  end
  local target
  if dir > 0 then
    for _, l in ipairs(lines) do if l > cur then target = l; break end end
  else
    for i = #lines, 1, -1 do if lines[i] < cur then target = lines[i]; break end end
  end
  if not target then
    return vim.notify(dir > 0 and 'No bookmarks / memos below current line'
                              or 'No bookmarks / memos above current line', vim.log.levels.INFO)
  end
  vim.api.nvim_win_set_cursor(0, { target, 0 })
  vim.cmd('normal! zz')
end
map('n', 'mn', function() jump_mark(1) end,  { desc = 'Bookmark / Memo next' })
map('n', 'mp', function() jump_mark(-1) end, { desc = 'Bookmark / Memo prev' })
map('n', 'ml', function()
  local bm_config = require('bookmarks').get_config()
  local title = '📖 Bookmarks'
  if bm_config.use_branch_specific then
    local branch = require('bookmarks.utils').get_current_branch()
    title = title .. (branch and string.format(' (branch: %s)', branch) or ' (branch: unknown)')
  end
  local active_list = bm_config.active_list or 'default'
  if active_list == 'all' then
    title = title .. ' [🔍 all lists]'
  elseif active_list == 'default' then
    title = title .. ' [📋 default]'
  else
    title = title .. string.format(' [📁 %s]', active_list)
  end
  title = title .. '  <C-l>=レイアウト切替 <C-d>=削除'

  require('telescope').extensions.bookmarks.list({
    prompt_title    = title,
    attach_mappings = function(prompt_bufnr, pmap)
      local function delete_bookmark()
        local as = require('telescope.actions.state')
        local current_picker = as.get_current_picker(prompt_bufnr)
        local selection = as.get_selected_entry()
        if not (selection and selection.value) then return end
        local bmk = selection.value
        local cfg = require('bookmarks').get_config()
        local branch = cfg.use_branch_specific and require('bookmarks.utils').get_current_branch() or nil
        require('bookmarks.storage').remove_bookmark(bmk.filename, bmk.line, bmk.project_root, branch, bmk.list)
        local bufnr = vim.fn.bufnr(bmk.filename)
        if bufnr ~= -1 then require('bookmarks.autocmds').refresh_buffer(bufnr) end
        current_picker:delete_selection(function()
          vim.notify('Bookmark deleted', vim.log.levels.INFO)
        end)
      end
      -- <C-l>（レイアウト切替）は config/telescope.lua の defaults.mappings で全 picker 共通に定義済み
      pmap('i', '<C-d>', delete_bookmark)
      pmap('n', '<C-d>', delete_bookmark)
      return true
    end,
  })
end, { desc = 'Bookmark list' })
-- Nerd Font 非対応環境での ? 表示を回避するため ASCII 文字に上書き
vim.fn.sign_define('BookmarkSign', {
  text   = '>>',
  texthl = 'BookmarkSignHighlight',
  numhl  = 'BookmarkSignHighlight',
  linehl = 'BookmarkHighlight',
})
-- _vimrc の colorscheme 適用で BookmarkHighlight が消えるため再定義
-- VimEnter: _vimrc source 完了後に確実に定義、ColorScheme: 以降の変更にも対応
local function restore_bookmark_hl()
  vim.api.nvim_set_hl(0, 'BookmarkHighlight',     { bg = '#594d3e', bold = true })
  vim.api.nvim_set_hl(0, 'BookmarkSignHighlight', { fg = '#FFE5B4', bold = true })
  require('bookmarks.autocmds').refresh_all_buffers()
end
vim.api.nvim_create_autocmd({ 'VimEnter', 'ColorScheme' }, {
  callback = restore_bookmark_hl,
})
