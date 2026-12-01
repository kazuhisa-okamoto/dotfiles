-- 終了時に開いていたファイル・ウィンドウ・タブを :mksession で保存し、
-- 次にファイルを指定せず (`nvim`)、またはディレクトリを1つだけ指定して (`nvim .`)
-- 起動したときに開き直す。
-- セッションは起動したディレクトリ (ディレクトリを指定したときはそのディレクトリ) と
-- git のブランチごとに stdpath("state")/sessions/ に保存される

-- persistence.nvim は保存・読み込みのときの作業ディレクトリでセッションの名前を決めるが、
-- project.nvim がファイルを開くたびにプロジェクトのルートへ cd するので、
-- サブディレクトリで起動すると保存先と次の起動で探す先がずれる。
-- どちらも start_dir で行って揃える。
-- lazy.nvim はどのプラグインの config より先にこのファイルを読むので、ここで決める。
-- config の中だと、先に設定された oil.nvim が argv(0) を oil:// の URL に書き換えていることがある。
-- VimEnter より前は project.nvim も cd しないので、getcwd() はまだ起動したディレクトリ
local dir_arg = vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1
local start_dir = dir_arg and vim.fn.fnamemodify(vim.fn.argv(0), ":p") or vim.fn.getcwd()

-- start_dir のセッションを開いて、開けたかを返す。無ければ作業ディレクトリを元に戻す
local function load_session()
  local cwd = vim.fn.getcwd()
  vim.fn.chdir(start_dir)
  vim.v.this_session = ""
  require("persistence").load()
  if vim.v.this_session == "" then
    vim.fn.chdir(cwd)
    return false
  end
  return true
end

return {
  "folke/persistence.nvim",
  -- 起動時に読み込むので遅延させない
  lazy = false,
  cond = not vim.g.vscode,
  keys = {
    { "<leader>qs", load_session, desc = "Restore the session for the startup directory" },
    { "<leader>qS", function() require("persistence").select() end, desc = "Select a session to restore" },
    { "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore the last session" },
    { "<leader>qd", function() require("persistence").stop() end, desc = "Don't save the session on exit" },
  },
  config = function()
    -- セッションに保存する項目。terminal / help / 空のウィンドウは復元しても意味がないので外す。
    -- curdir も外して、ファイル名を絶対パスで書かせる。相対パスだと、読み込みの途中で
    -- project.nvim が cd したあとのファイルが別のディレクトリから開かれる
    vim.opt.sessionoptions = "buffers,folds,tabpages,winsize"

    require("persistence").setup()

    local group = vim.api.nvim_create_augroup("PersistenceConfig", { clear = true })
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = "PersistenceSavePre",
      callback = function()
        vim.fn.chdir(start_dir)
      end,
    })

    local read_stdin = false
    vim.api.nvim_create_autocmd("StdinReadPre", {
      group = group,
      callback = function()
        read_stdin = true
      end,
    })

    -- ファイルを指定しないか、ディレクトリを1つだけ指定して起動したときだけ自動で開き直す。
    -- WezTerm の workspace 復元 (nvim -S <file>) で起動したときは v:this_session が入るので開かない
    vim.api.nvim_create_autocmd("VimEnter", {
      group = group,
      -- セッションで開いたバッファでも FileType などの autocmd を動かす
      nested = true,
      callback = function()
        if read_stdin or vim.v.this_session ~= "" or not (dir_arg or vim.fn.argc() == 0) then
          return
        end
        local start_buf = vim.api.nvim_get_current_buf()
        -- ディレクトリを指定したときは、セッションを開けたら oil.nvim のディレクトリの一覧のバッファを閉じる。
        -- 開けなければ今までどおり一覧を出しておく
        if load_session() and dir_arg and vim.api.nvim_buf_is_valid(start_buf)
            and #vim.fn.win_findbuf(start_buf) == 0 then
          pcall(vim.api.nvim_buf_delete, start_buf, { force = true })
        end
      end,
    })
  end,
}
