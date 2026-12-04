-- yazi.nvim: nvim の中で yazi（ファイルマネージャー）をフローティング表示する
-- yazi 側の設定（theme / keymap / plugins）は YAZI_CONFIG_HOME（dotfiles/yazi）がそのまま使われる

-- nvim で編集できないファイル（Office・PDF・画像など）は OS の既定アプリで開く拡張子
-- 通常は yazi 側の Enter（dotfiles/yazi/plugins/smart-open.yazi）が yazi を残したまま開くので、ここは保険
-- （拡張子を変えるときは smart-open.yazi の表も合わせる）
-- （csv や svg はテキストなので nvim で開く。exe などは誤って実行しないよう対象にしない）
local external_exts = {
  xlsx = true, xlsm = true, xls = true,
  docx = true, doc = true, pptx = true, ppt = true,
  pdf = true,
  png = true, jpg = true, jpeg = true, gif = true, bmp = true,
  zip = true, ['7z'] = true,
}

-- yazi で Enter を押したときの開き方: 上の拡張子は既定アプリ（vim.ui.open）、それ以外は nvim で開く
local function open_file(chosen_file, config, state)
  local ext = (chosen_file:match('%.([^./\\]+)$') or ''):lower()
  if external_exts[ext] then
    local path = chosen_file
    if vim.fn.has('win32') == 1 then
      -- Windows: C:/... の / 区切りだと開けないことがあるため \ に変える（cmd /c start で開く）
      path = path:gsub('/', '\\')
    end
    local _, err = vim.ui.open(path)
    if err then vim.notify('yazi: ' .. err, vim.log.levels.ERROR) end
    return
  end
  require('yazi.openers').open_file(chosen_file, config, state)
end

return {
  {
    'mikavilpas/yazi.nvim',
    version = '*',  -- 最新の安定版
    event = 'VeryLazy',
    dependencies = {
      { 'nvim-lua/plenary.nvim', lazy = true },
    },
    keys = {
      { '<leader>-',  mode = { 'n', 'v' }, '<cmd>Yazi<cr>', desc = 'yazi: 今のファイルの場所で開く' },
      { '<leader>cw', '<cmd>Yazi cwd<cr>',    desc = 'yazi: nvim の作業ディレクトリで開く' },
      -- README の推奨は <C-Up> だが HHKB では押しにくいため <leader>y にする
      { '<leader>y',  '<cmd>Yazi toggle<cr>', desc = 'yazi: 前回の yazi を再開' },
    },
    opts = {
      -- ディレクトリを開いたときに yazi を使うか（NERDTree を使っているので false のまま）
      open_for_directories = false,
      -- Enter で開くとき、Excel などは既定アプリで開く（上の open_file）
      open_file_function = open_file,
      keymaps = {
        show_help = '<f1>',
      },
    },
  },
}
