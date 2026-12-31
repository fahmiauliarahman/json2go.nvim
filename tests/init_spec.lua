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

  local function insert_in_module(go_mod)
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir .. "/pkg", "p")
    vim.fn.writefile(go_mod, dir .. "/go.mod")
    vim.cmd("edit! " .. dir .. "/pkg/event.go")
    json2go.setup({ notify_on_success = false })
    json2go._do_convert('[{"id": "f81d4fae-7dec-11d0-a765-00a0c91e6bf6"}, {}]', "Event")
    return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  end

  it("reads the Go version from the go.mod above the file", function()
    local text = insert_in_module({ "module x", "", "go 1.23.4" })

    assert.is_not_nil(text:find('ID string `json:"id,omitempty"`', 1, true), text)
  end)

  it("reads a go.mod with no go line as an old version", function()
    local text = insert_in_module({ "module x" })

    assert.is_not_nil(text:find('ID string `json:"id,omitempty"`', 1, true), text)
  end)

  it("uses the latest features for a go.mod with a new Go version", function()
    local text = insert_in_module({ "module x", "", "go 1.27" })

    assert.is_not_nil(text:find('ID uuid.UUID `json:"id,omitzero"`', 1, true), text)
  end)
end)
