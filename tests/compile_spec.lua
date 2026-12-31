local converter = require("json2go.converter")

local input = [=[{
  "2fa": true, "@type": "x", "userId": 1, "user_id": 2, "rate": 10.0, "nothing": null, "empty": {}, "list": [],
  "id": "f81d4fae-7dec-11d0-a765-00a0c91e6bf6", "createdAt": "2024-01-15T10:30:00Z",
  "data": { "data": { "id": 1 } },
  "a": { "meta": { "x": 1 } }, "b": { "meta": { "y": "s" } },
  "items": [ { "id": 1, "note": null }, { "id": 2, "note": "n", "seen": "2024-01-15T10:30:00+07:00" } ],
  "grid": [ [ { "v": 1 } ], [] ],
  "odd": { "a,b": 1, "-": 2, "a`b": 3, "a\"b": 4, "a'b": 5, "a\\b": 6, "": 7, "a\nb": 8 },
  "😀 mood": 1, "café": 2, "名前": { "id": 3 }, "a b:c.d$e": true
}]=]

-- The go line in go.mod limits the language features, so an old version rejects newer syntax.
local targets = {
  {
    version = "1.27",
    json_import = "encoding/json/v2",
    decode = { "\tif err := json.Unmarshal(input, &v, json.RejectUnknownMembers(true)); err != nil {" },
  },
  {
    version = "1.17",
    json_import = "encoding/json",
    decode = { "\tif err := json.Unmarshal(input, &v); err != nil {" },
  },
}

describe("generated Go code", function()
  for _, target in ipairs(targets) do
    it("is gofmt-clean and decodes its input with Go " .. target.version, function()
      local types, err, imports = converter.convert(input, "Root", target.version)
      assert.is_nil(err)

      local lines = { "package main", "", "import (", '\t"' .. target.json_import .. '"', '\t"os"' }
      for _, pkg in ipairs(imports) do
        table.insert(lines, string.format('\t"%s"', pkg))
      end
      vim.list_extend(lines, { ")", "" })
      vim.list_extend(lines, vim.split(types, "\n"))
      vim.list_extend(lines, {
        "",
        "func main() {",
        '\tinput, err := os.ReadFile("input.json")',
        "\tif err != nil {",
        "\t\tpanic(err)",
        "\t}",
        "\tvar v Root",
        target.decode[1],
        "\t\tpanic(err)",
        "\t}",
        "}",
      })

      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, "p")
      vim.fn.writefile({ "module check", "", "go " .. target.version }, dir .. "/go.mod")
      vim.fn.writefile(lines, dir .. "/main.go")
      vim.fn.writefile(vim.split(input, "\n"), dir .. "/input.json")

      assert.are.equal("", vim.fn.system({ "gofmt", "-l", dir .. "/main.go" }))
      local out = vim.fn.system({ "go", "-C", dir, "run", "." })
      assert.are.equal(0, vim.v.shell_error, out)
    end)
  end
end)
