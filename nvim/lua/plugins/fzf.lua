return {
  "ibhagwan/fzf-lua",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  config = function()
    require("fzf-lua").setup({
      files = {
        -- fzf-lua はアイコン付きの行 (「アイコン + U+2002 + パス」) でアイコンを
        -- 検索対象から外すために既定で --nth "-1.." を付ける。Windows では
        -- 引数に "-1.." を含むと fzf を起動する jobstart が毎回 0.5〜2 秒止まる
        -- (環境によるものと思われる。"2.." や "-1" では止まらない)。
        -- 区切りは 1 つだけなので "2.." でも同じ範囲 (パス全体) になる
        fzf_opts = { ["--nth"] = "2.." },
      },
    })

    local fzf = require("fzf-lua")
    vim.keymap.set("n", "<leader>ff", fzf.files)
    vim.keymap.set("n", "<leader>fg", fzf.live_grep)
    vim.keymap.set("n", "<leader>fb", fzf.buffers)
    vim.keymap.set("n", "<leader>fh", fzf.help_tags)
  end,
}
