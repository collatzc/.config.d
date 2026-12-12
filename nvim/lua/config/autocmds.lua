-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- 系统深浅色切换(auto-dark-mode 改 background)或配色重载后,
-- 强制 lualine 全量重建状态栏高亮。否则新旧主题的格子会混在一起,
-- 表现为 powerline 分隔符和相邻色块颜色对不上(色差)。
local lualine_refresh_grp = vim.api.nvim_create_augroup("lualine_refresh_on_theme_change", { clear = true })
local function refresh_lualine()
  vim.schedule(function()
    -- trouble 状态栏组件(lualine_c 里的函数名)会把文本段高亮固化在
    -- trouble.config.highlights._fixed 缓存里(背景取首次渲染时的 lualine_c_normal),
    -- 之后换主题不再重算,背景就停留在旧主题上;先清缓存让它按新主题重建
    pcall(function()
      require("trouble.config.highlights")._fixed = {}
    end)
    local ok, lualine = pcall(require, "lualine")
    if ok then
      lualine.refresh({ place = { "statusline" }, scope = "all" })
    end
  end)
end
vim.api.nvim_create_autocmd("ColorScheme", { group = lualine_refresh_grp, callback = refresh_lualine })
vim.api.nvim_create_autocmd("OptionSet", { group = lualine_refresh_grp, pattern = "background", callback = refresh_lualine })

-- 文本类文件(text/markdown/typst/plaintex/gitcommit)由 LazyVim 默认的 lazyvim_wrap_spell
-- 打开 spell(spelllang=en),但 vim spell 没有中/日/韩词典,中文内容会被整段标成拼写错误。
-- 这里按缓冲区语言检测:主要内容是 CJK(vim spell 不支持)就不启用 spell。
-- 用与 lazyvim_wrap_spell 相同的 pattern 再注册一个回调;本文件在 lazyvim.config.autocmds
-- 之后加载,因此本回调必然在其后执行,只需按需把 spell 关掉。
local spell_lang_grp = vim.api.nvim_create_augroup("spell_by_language", { clear = true })

-- 统计 text 中匹配 pat 的次数(gsub 的第二个返回值)
local function count_pattern(text, pat)
  return select(2, text:gsub(pat, ""))
end

-- 采样缓冲区开头 400 行,估算 CJK 字符占"文字字符"的比例
local function cjk_ratio(bufnr)
  local ok, lines = pcall(vim.api.nvim_buf_get_lines, bufnr, 0, 400, false)
  if not ok then
    return 0
  end
  local text = table.concat(lines, "\n")
  local cjk = count_pattern(text, "[\228-\239][\128-\191][\128-\191]") -- 汉字/谚文/全角符号 U+4000–U+FFFF
    + count_pattern(text, "\227[\129-\131][\128-\191]") -- 日文假名 U+3040–U+30FF
  local latin = count_pattern(text, "[%a]")
  if cjk + latin == 0 then
    return 0
  end
  return cjk / (cjk + latin)
end

vim.api.nvim_create_autocmd("FileType", {
  group = spell_lang_grp,
  pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
  callback = function(args)
    -- CJK 占比 > 10% 视为主要语言不受支持,关闭 spell;英文为主的文件不受影响。
    -- 手动 <leader>us 切换发生在 FileType 之后,不会被这里覆盖。
    if vim.opt_local.spell:get() and cjk_ratio(args.buf) > 0.1 then
      vim.opt_local.spell = false
    end
  end,
})
