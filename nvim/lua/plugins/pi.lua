-- pi coding agent (https://pi.dev) 集成：pi --mode rpc 后台运行，编辑器内聊天 + diff 审阅
-- 需要 ~/.pi/agent/extensions/diff-review.ts（edit/write 走 nvim 两栏 diff 审阅）
return {
  {
    "alex35mil/pi.nvim",
    -- 可选：仅 :PiPasteImage（粘贴剪贴板图片）需要
    dependencies = { "HakonHarnes/img-clip.nvim" },
    cmd = { "Pi", "PiContinue", "PiResume", "PiToggleChat", "PiSelectModel" },
    opts = {
      process = {
        -- --approve：信任项目本地 pi 文件（缺省无交互弹窗会启动失败）
        cmd = { "pi", "--approve", "--mode", "rpc" },
      },
    },
    keys = {
      { "<leader>ap", "<Cmd>Pi layout=side<CR>", desc = "Pi 侧边面板", mode = { "n", "v" } },
      { "<leader>aP", "<Cmd>Pi layout=float<CR>", desc = "Pi 浮动面板", mode = { "n", "v" } },
      { "<leader>am", "<Cmd>PiSendMention<CR>", desc = "Pi 引用文件/选区", mode = { "n", "v" } },
      { "<leader>ac", "<Cmd>PiContinue<CR>", desc = "Pi 继续上次会话", mode = { "n", "v" } },
      { "<leader>ar", "<Cmd>PiResume<CR>", desc = "Pi 恢复历史会话", mode = { "n", "v" } },
    },
  },
}
