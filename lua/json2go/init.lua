local converter = require("json2go.converter")

local M = {}

M.config = {
  default_struct_name = "T",
  notify_on_success = true,
  auto_paste = true,
  show_preview = false,
}

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

function M.get_clipboard()
  local clipboard = vim.fn.getreg("+")
  if clipboard == "" then
    clipboard = vim.fn.getreg("*")
  end
  if clipboard == "" then
    clipboard = vim.fn.getreg('"')
  end
  return clipboard
end

function M.get_visual_selection()
  local start_pos = vim.fn.getpos("'<")
  local end_pos = vim.fn.getpos("'>")

  local start_line = start_pos[2]
  local end_line = end_pos[2]

  local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)

  if #lines == 0 then
    return ""
  end

  local start_col = start_pos[3]
  local end_col = end_pos[3]

  if #lines == 1 then
    lines[1] = lines[1]:sub(start_col, end_col)
  else
    lines[1] = lines[1]:sub(start_col)
    lines[#lines] = lines[#lines]:sub(1, end_col)
  end

  return table.concat(lines, "\n")
end

function M.convert_from_clipboard(struct_name)
  local json_string = M.get_clipboard()

  if json_string == "" then
    vim.notify("Clipboard is empty", vim.log.levels.ERROR)
    return
  end

  if struct_name and struct_name ~= "" then
    M._do_convert(json_string, struct_name)
  else
    vim.ui.input({ prompt = "Enter struct name: ", default = M.config.default_struct_name }, function(input)
      if input and input ~= "" then
        M._do_convert(json_string, input)
      else
        vim.notify("Conversion cancelled", vim.log.levels.WARN)
      end
    end)
  end
end

function M.convert_from_selection(struct_name)
  local json_string = M.get_visual_selection()

  if json_string == "" then
    vim.notify("No selection", vim.log.levels.ERROR)
    return
  end

  if struct_name and struct_name ~= "" then
    M._do_convert(json_string, struct_name)
  else
    vim.ui.input({ prompt = "Enter struct name: ", default = M.config.default_struct_name }, function(input)
      if input and input ~= "" then
        M._do_convert(json_string, input)
      else
        vim.notify("Conversion cancelled", vim.log.levels.WARN)
      end
    end)
  end
end

-- Only a Go file with a package clause can take an import.
local function add_imports(packages)
  local package_row
  local imported = {}
  local in_block = false

  for row, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    if line:match("^package%s") then
      package_row = row
    elseif line:match("^import%s*%(") then
      in_block = true
    elseif in_block and line:match("^%s*%)") then
      in_block = false
    elseif in_block or line:match("^import%s") then
      -- The last path element, so that github.com/google/uuid also counts as uuid.
      local path = line:match('"([^"]+)"')
      if path then
        imported[path:match("[^/]+$")] = true
      end
    end
  end

  if not package_row then
    return
  end

  local lines = {}
  for _, package_name in ipairs(packages) do
    if not imported[package_name] then
      vim.list_extend(lines, { "", string.format('import "%s"', package_name) })
    end
  end
  vim.api.nvim_buf_set_lines(0, package_row, package_row, false, lines)
end

-- The Go version of the module that holds the current file. nil means the latest.
local function module_go_version()
  local path = vim.api.nvim_buf_get_name(0)
  local dir = path ~= "" and vim.fs.dirname(path) or vim.fn.getcwd()
  local go_mod = vim.fs.find("go.mod", { upward = true, path = dir, type = "file" })[1]
  if not go_mod then
    return nil
  end
  for _, line in ipairs(vim.fn.readfile(go_mod)) do
    local version = line:match("^go%s+(%d+%.%d+)")
    if version then
      return version
    end
  end
  -- Go reads a go.mod with no go line as 1.16.
  return "1.16"
end

function M._do_convert(json_string, struct_name)
  local result, err, packages = converter.convert(json_string, struct_name, module_go_version())

  if err then
    vim.notify("Error: " .. err, vim.log.levels.ERROR)
    return
  end

  if not result then
    vim.notify("Failed to convert JSON", vim.log.levels.ERROR)
    return
  end

  -- Auto paste at cursor position
  if M.config.auto_paste then
    local lines = vim.split(result, "\n")
    local row = vim.api.nvim_win_get_cursor(0)[1]
    vim.api.nvim_buf_set_lines(0, row, row, false, lines)
    add_imports(packages)

    if M.config.notify_on_success then
      vim.notify("Go struct inserted!", vim.log.levels.INFO)
    end
    return
  end

  -- Copy to clipboard
  vim.fn.setreg("+", result)
  vim.fn.setreg("*", result)
  vim.fn.setreg('"', result)

  if M.config.notify_on_success then
    vim.notify("Go struct copied to clipboard!", vim.log.levels.INFO)
  end

  -- Show preview window if enabled
  if M.config.show_preview then
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(result, "\n"))
    vim.api.nvim_buf_set_option(buf, "filetype", "go")

    local width = math.min(80, vim.o.columns - 4)
    local height = math.min(20, #vim.split(result, "\n") + 2)

    local row = math.floor((vim.o.lines - height) / 2)
    local col = math.floor((vim.o.columns - width) / 2)

    vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = width,
      height = height,
      row = row,
      col = col,
      style = "minimal",
      border = "rounded",
      title = " Go Struct (press q or <Esc> to close) ",
      title_pos = "center",
    })

    vim.api.nvim_buf_set_keymap(buf, "n", "q", ":close<CR>", { noremap = true, silent = true })
    vim.api.nvim_buf_set_keymap(buf, "n", "<Esc>", ":close<CR>", { noremap = true, silent = true })
    vim.api.nvim_buf_set_option(buf, "modifiable", false)
  end
end

function M.paste_struct()
  local struct = vim.fn.getreg("+")
  if struct == "" then
    vim.notify("No struct in clipboard", vim.log.levels.ERROR)
    return
  end

  local lines = vim.split(struct, "\n")
  local row = vim.api.nvim_win_get_cursor(0)[1]
  vim.api.nvim_buf_set_lines(0, row, row, false, lines)
end

return M
