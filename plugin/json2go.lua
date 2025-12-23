if vim.g.loaded_json2go then
  return
end
vim.g.loaded_json2go = true

vim.api.nvim_create_user_command("Json2Go", function(opts)
  local json2go = require("json2go")
  json2go.convert_from_clipboard(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  desc = "Convert JSON from clipboard to Go struct",
})

vim.api.nvim_create_user_command("Json2GoSelection", function(opts)
  local json2go = require("json2go")
  json2go.convert_from_selection(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  range = true,
  desc = "Convert selected JSON to Go struct",
})

vim.api.nvim_create_user_command("Json2GoPaste", function()
  local json2go = require("json2go")
  json2go.paste_struct()
end, {
  desc = "Paste the generated Go struct at cursor position",
})
