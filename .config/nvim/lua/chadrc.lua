---@type ChadrcConfig
local M = {}

M.base46 = {
  theme = "wallsync",

  transparency = true,

  hl_override = {
    Comment = { italic = true },
    ["@comment"] = { italic = true },
  },
}

M.nvdash = {
  load_on_startup = true,
}

return M
