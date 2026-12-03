-- yazi.nvim: nvim の中で yazi（ファイルマネージャー）をフローティング表示する
-- yazi 側の設定（theme / keymap / plugins）は YAZI_CONFIG_HOME（dotfiles/yazi）がそのまま使われる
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
      keymaps = {
        show_help = '<f1>',
      },
    },
  },
}
