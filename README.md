# json2go.nvim

A Neovim plugin for Go developers to convert JSON to Go struct definitions. Read JSON from your clipboard, enter a struct name, and get properly formatted Go code.

## Features

- **Clipboard Integration**: Read JSON directly from your system clipboard
- **Visual Selection**: Convert selected JSON text in your buffer
- **Auto Paste**: Automatically inserts the generated struct below the cursor line
- **Smart Naming**: Automatically converts JSON keys to PascalCase Go field names
- **Nested Structs**: Generates separate struct definitions for nested objects
- **Array Merging**: Uses all objects in an array, and marks missing keys with `omitzero`
- **Your Go Version**: Reads the `go` line in your `go.mod`, and writes code that this version compiles
- **Difficult Keys**: Uses a map for an object with a key that a `json` tag cannot hold
- **Imports**: Adds missing `time` and `uuid` imports when it inserts a struct into a file with a `package` line
- **Acronym Handling**: Properly handles common acronyms (ID, URL, API, HTTP, JSON, etc.)

## Requirements

- Neovim 0.10 or later
- Any Go version for the generated types. See [Go versions](#go-versions)

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "fahmiauliarahman/json2go.nvim",
  ft = "go",
  config = function()
    require("json2go").setup()
  end,
  keys = {
    { "<leader>jg", "<cmd>Json2Go<cr>", desc = "JSON to Go struct (clipboard)" },
    { "<leader>js", ":Json2GoSelection<cr>", mode = "v", desc = "JSON to Go struct (selection)" },
  },
}
```

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
  "fahmiauliarahman/json2go.nvim",
  config = function()
    require("json2go").setup()
  end,
}
```

## Usage

### From Clipboard

1. Copy JSON to your clipboard
2. Position cursor where you want the struct inserted
3. Run `:Json2Go` or press `<leader>jg`
4. Enter the top-level struct name when prompted
5. The generated Go struct is automatically inserted at cursor position

```
:Json2Go Response
```

### From Visual Selection

1. Select JSON text in your buffer
2. Run `:Json2GoSelection` or press `<leader>js`
3. Enter the top-level struct name when prompted
4. The generated Go struct is automatically inserted at cursor position

## Example

**Input JSON (in clipboard):**

```json
{
  "originalExternalId": "merchant-x-external-id",
  "originalPartnerReferenceNo": "merchant-order-id",
  "partnerRefundNo": "merchant-refund-no",
  "userId": "gopay-order-id",
  "refundAmount": {
    "value": "10000.00",
    "currency": "IDR"
  },
  "reason": "some-reason",
  "additionalInfo": {
    "paymentProviderMetadata": {}
  }
}
```

**Command:**

```
:Json2Go RefundRequest
```

**Output:**

```go
type RefundRequest struct {
	AdditionalInfo             AdditionalInfo `json:"additionalInfo"`
	OriginalExternalID         string         `json:"originalExternalId"`
	OriginalPartnerReferenceNo string         `json:"originalPartnerReferenceNo"`
	PartnerRefundNo            string         `json:"partnerRefundNo"`
	Reason                     string         `json:"reason"`
	RefundAmount               RefundAmount   `json:"refundAmount"`
	UserID                     string         `json:"userId"`
}

type AdditionalInfo struct {
	PaymentProviderMetadata PaymentProviderMetadata `json:"paymentProviderMetadata"`
}

type PaymentProviderMetadata struct {
}

type RefundAmount struct {
	Currency string `json:"currency"`
	Value    string `json:"value"`
}
```

### Arrays of objects

All objects in an array are merged into one type.

```json
{"users": [{"id": 1, "email": null}, {"id": 2, "email": "a@b.co", "admin": true}]}
```

```go
type Response struct {
	Users []Users `json:"users"`
}

type Users struct {
	Admin bool    `json:"admin,omitzero"`
	Email *string `json:"email"`
	ID    int64   `json:"id"`
}
```

### Keys that a `json` tag cannot hold

Go does not accept these keys in a `json` tag: an empty key, a key that is only `-`, and a key with a comma, a quote, a backslash, a backtick or a control character such as a newline. An object with such a key becomes a map, so no key is lost. The value type fits all values of the object.

```json
{"labels": {"a,b": "x", "c": "y"}}
```

```go
type Response struct {
	Labels map[string]string `json:"labels"`
}
```

## Go versions

The plugin looks for a `go.mod` in the directory of the current file, then in the directories above it, and reads its `go` line. You do not set anything.

| `go` line | UUID string | Optional field | `null` or unknown value |
|-----------|-------------|----------------|-------------------------|
| 1.27 or later | `uuid.UUID` | `omitzero` | `any` |
| 1.24 - 1.26 | `string` | `omitzero` | `any` |
| 1.18 - 1.23 | `string` | `omitempty` | `any` |
| before 1.18 | `string` | `omitempty` | `interface{}` |

- With no `go.mod`, the plugin uses the latest form.
- A `go.mod` with no `go` line counts as Go 1.16.
- `omitempty` does not omit an empty nested struct or a zero `time.Time` when you encode.

The examples in this file show the output for Go 1.27.

## Configuration

```lua
require("json2go").setup({
  default_struct_name = "T",         -- Default struct name shown in prompt
  notify_on_success = true,          -- Show notification when done
  auto_paste = true,                 -- Auto paste at cursor (set false to copy to clipboard only)
  show_preview = false,              -- Show floating preview window (only when auto_paste = false)
})
```

## Keybindings

The plugin doesn't set any keybindings by default. Recommended mappings:

```lua
vim.keymap.set("n", "<leader>jg", "<cmd>Json2Go<cr>", { desc = "JSON to Go struct (clipboard)" })
vim.keymap.set("v", "<leader>js", ":Json2GoSelection<cr>", { desc = "JSON to Go struct (selection)" })
```

Use `:` and not `<cmd>` for the selection mapping. With `<cmd>`, Neovim has not saved the selection when the command runs.

## Commands

| Command | Description |
|---------|-------------|
| `:Json2Go [name]` | Convert JSON from clipboard and insert at cursor. Optional struct name. |
| `:Json2GoSelection [name]` | Convert selected JSON and insert at cursor. Optional struct name. |
| `:Json2GoPaste` | Insert the content of the system clipboard (`+` register) below the cursor line. Use it after a conversion with `auto_paste = false`. |

## How It Works

1. **JSON Parsing**: Uses Neovim's built-in `vim.fn.json_decode()`
2. **Type Inference**: Automatically detects Go types from JSON values
3. **Nested Processing**: Recursively processes nested objects into separate structs
4. **Name Conversion**: Converts `camelCase` and `snake_case` to `PascalCase`, and removes symbols and emoji from names
5. **Acronym Handling**: Recognizes common acronyms (ID, URL, API, etc.) and capitalizes them
6. **Type Names**: Objects with the same key and the same fields share one type. If the fields differ, the parent name is added (`BMeta`)

## Supported Types

The table shows Go 1.27. See [Go versions](#go-versions) for older Go.

| JSON Type | Go Type |
|-----------|---------|
| `string` | `string` |
| `number` (integer) | `int64` |
| `number` with a decimal point or exponent | `float64` |
| `boolean` | `bool` |
| `null` | `any` |
| `null` mixed with a value in an array | pointer, for example `*string` |
| mixed types in an array | `any` |
| empty array | `[]any` |
| `object` | Named struct |
| `object` with a key that a `json` tag cannot hold | `map[string]T` |
| `array` | Slice of the type that fits all items |
| RFC 3339 date-time string | `time.Time` |
| UUID string | `uuid.UUID` |

## Limitations

- A map has no named fields. If one key of an object needs a map, all keys of that object are in the map.
- Field names keep ASCII letters and digits, letters that have upper and lower case, and kana, CJK and Hangul characters. Other characters, for example Arabic or Thai letters, are not in the name. The `json` tag keeps the full key.
- Types come from the sample only. Check the output before you use it.

## Development

Tests need Neovim, Go 1.27 and [plenary.nvim](https://github.com/nvim-lua/plenary.nvim). `make test` clones plenary.nvim to `/tmp/plenary.nvim` if it is missing.

```sh
make test
make lint
```

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

[MIT](LICENSE)
