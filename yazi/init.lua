-- yazi 起動時の設定（Lua）

-- yazi で移動したフォルダも zoxide に記録する
-- シェルの cd（zoxide）と yazi の Z の候補に、yazi で開いたフォルダも出るようになる
require("zoxide"):setup { update_db = true }

-- g s で戻れるように、Yazi を起動して最初に開いたフォルダを覚えておく（plugins/go-start.yazi）
require("go-start"):setup()
