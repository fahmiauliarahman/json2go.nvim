local json2go = require("json2go")

describe("json2go", function()
  local function insert(buffer_lines, json)
    vim.cmd("enew!")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, buffer_lines)
    vim.api.nvim_win_set_cursor(0, { #buffer_lines, 0 })
    json2go.setup({ notify_on_success = false })
    json2go._do_convert(json, "Event")
    return vim.api.nvim_buf_get_lines(0, 0, -1, false)
  end

  it("adds the missing import after the package clause", function()
    local lines = insert({ "package main", "" }, '{"at": "2024-01-15T10:30:00Z"}')

    assert.are.same(
      { "package main", "", 'import "time"', "", "type Event struct {", '\tAt time.Time `json:"at"`', "}" },
      lines
    )
  end)

  it("does not add an import that the file has", function()
    local lines = insert({ "package main", "", "import (", '\t"time"', ")", "" }, '{"at": "2024-01-15T10:30:00Z"}')
    local _, count = table.concat(lines, "\n"):gsub('"time"', "")

    assert.are.equal(1, count)
  end)
end)
