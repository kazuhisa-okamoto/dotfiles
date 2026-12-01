-- The main branch is the rewrite that supports Neovim 0.12+.
-- It needs the tree-sitter CLI (0.26.1+), a C compiler, tar and curl to build parsers.
local parsers = {
  "python",
  "cpp",
  "rust",
  "typescript",
  "tsx",
  "markdown",
  "markdown_inline",
}

-- Filetypes that use the parsers above (tsx is the typescriptreact filetype).
local filetypes = {
  "python",
  "cpp",
  "rust",
  "typescript",
  "typescriptreact",
  "markdown",
}

-- The company network blocks curl downloads from codeload.github.com, so parser sources are fetched with git.
local src_root = vim.fs.joinpath(vim.fn.stdpath("cache"), "treesitter-src")

local function git_checkout(url, revision, dir)
  -- .git/HEAD holds a SHA even when revision is a tag such as v0.25.0.
  local stamp = vim.fs.joinpath(dir, ".git", "nvim-treesitter-revision")
  if vim.uv.fs_stat(stamp) and vim.fn.readfile(stamp)[1] == revision then
    return true
  end
  vim.fn.mkdir(dir, "p")
  for _, args in ipairs({
    { "init", "--quiet" },
    { "fetch", "--quiet", "--depth", "1", url, revision },
    { "checkout", "--quiet", "--detach", "FETCH_HEAD" },
  }) do
    local r = vim.system(vim.list_extend({ "git", "-C", dir }, args), { text = true }):wait()
    if r.code ~= 0 then
      vim.notify(("treesitter: git %s failed for %s\n%s"):format(args[1], url, r.stderr), vim.log.levels.ERROR)
      return false
    end
  end
  vim.fn.writefile({ revision }, stamp)
  return true
end

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    -- nvim-treesitter fires this after reloading its parser table, before installing.
    vim.api.nvim_create_autocmd("User", {
      pattern = "TSUpdate",
      callback = function()
        local ts_parsers = require("nvim-treesitter.parsers")
        -- Include dependencies such as c (required by cpp), which are installed alongside.
        for _, lang in ipairs(require("nvim-treesitter.config").norm_languages(parsers)) do
          local info = ts_parsers[lang] and ts_parsers[lang].install_info
          if info and info.url and info.revision and not info.path then
            local dir = vim.fs.joinpath(src_root, (info.url:gsub("%.git$", "")):match("[^/]+$"))
            if git_checkout(info.url, info.revision, dir) then
              info.path = dir
            end
          end
        end
      end,
    })

    require("nvim-treesitter").install(parsers)

    vim.api.nvim_create_autocmd("FileType", {
      pattern = filetypes,
      callback = function(args)
        if not pcall(vim.treesitter.start, args.buf) then
          return
        end
        vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end,
    })
  end,
}
