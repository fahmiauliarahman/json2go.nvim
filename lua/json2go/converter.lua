local utils = require("json2go.utils")

local M = {}

local string_types = { ["string"] = true, ["time.Time"] = true, ["uuid.UUID"] = true }
local number_types = { int64 = true, float64 = true }

local merge

-- A missing version, or one that is not 1.x, means the latest Go.
local function go_minor(version)
  local major, minor = (version or ""):match("^(%d+)%.(%d+)")
  return major == "1" and tonumber(minor) or math.huge
end

local function merge_fields(a, b)
  local fields = {}
  for key, field in pairs(a) do
    local other = b[key]
    fields[key] = {
      shape = other and merge(field.shape, other.shape) or field.shape,
      optional = field.optional or not other or other.optional,
    }
  end
  for key, field in pairs(b) do
    if not a[key] then
      fields[key] = { shape = field.shape, optional = true }
    end
  end
  return fields
end

-- Combines two shapes into one type that can hold the values of both.
function merge(a, b)
  if not a then
    return b
  end
  if not b then
    return a
  end
  if a.kind == "null" or b.kind == "null" then
    local other = a.kind == "null" and b or a
    return vim.tbl_extend("force", other, { nullable = true })
  end

  local merged = { kind = a.kind, nullable = a.nullable or b.nullable }
  if a.kind == b.kind then
    if a.kind == "array" then
      merged.elem = merge(a.elem, b.elem)
    elseif a.kind == "object" then
      merged.fields = merge_fields(a.fields, b.fields)
    end
  elseif string_types[a.kind] and string_types[b.kind] then
    merged.kind = "string"
  elseif number_types[a.kind] and number_types[b.kind] then
    merged.kind = "float64"
  else
    merged.kind = "any"
  end
  return merged
end

local function shape_of(value, has_uuid)
  if value == vim.NIL then
    return { kind = "null" }
  end

  local kind = utils.infer_go_type(value)
  if kind == "uuid.UUID" and not has_uuid then
    kind = "string"
  end

  local shape = { kind = kind }
  if kind == "object" then
    shape.fields = {}
    for key, field_value in pairs(value) do
      shape.fields[key] = { shape = shape_of(field_value, has_uuid) }
    end
  elseif kind == "array" then
    for _, item in ipairs(value) do
      shape.elem = merge(shape.elem, shape_of(item, has_uuid))
    end
  end
  return shape
end

local function sorted_keys(tbl)
  local keys = vim.tbl_keys(tbl)
  table.sort(keys)
  return keys
end

-- Go rejects these characters in a json tag name, and reads an empty name or "-" differently.
local function fits_in_tag(key)
  return key ~= "" and key ~= "-" and not key:find("[,\\'\"`%c]")
end

-- An object with a key that no tag can hold becomes a map, which keeps every key.
local function is_map(shape)
  for key in pairs(shape.fields) do
    if not fits_in_tag(key) then
      return true
    end
  end
  return false
end

local function map_value_shape(shape)
  local value
  for _, key in ipairs(sorted_keys(shape.fields)) do
    value = merge(value, shape.fields[key].shape)
  end
  return value
end

-- Two objects can share one Go type only if their signatures are equal.
local function signature(shape)
  if not shape or shape.kind == "null" or shape.kind == "any" then
    return "any"
  end
  if shape.kind == "array" then
    return "[]" .. signature(shape.elem)
  end
  if shape.kind == "object" and is_map(shape) then
    return "map[" .. signature(map_value_shape(shape)) .. "]"
  end

  local result = shape.nullable and "*" or ""
  if shape.kind ~= "object" then
    return result .. shape.kind
  end

  local parts = {}
  for _, key in ipairs(sorted_keys(shape.fields)) do
    local field = shape.fields[key]
    table.insert(parts, string.format("%q%s:%s", key, field.optional and "?" or "", signature(field.shape)))
  end
  return result .. "{" .. table.concat(parts, ";") .. "}"
end

local render

local function declare_struct(shape, name, parent, out)
  local sig = signature({ kind = "object", fields = shape.fields })
  local candidate, n = name, 1
  while out.signatures[candidate] and out.signatures[candidate] ~= sig do
    n = n + 1
    candidate = parent .. name .. (n > 2 and n - 1 or "")
  end
  if out.signatures[candidate] then
    return candidate
  end
  out.signatures[candidate] = sig

  -- Inserted before the fields are rendered, so that a parent comes before its children.
  local struct_def = { name = candidate, fields = {} }
  table.insert(out.structs, struct_def)

  local used_names = {}
  for _, key in ipairs(sorted_keys(shape.fields)) do
    local field = shape.fields[key]
    local base_name = utils.to_exported_name(key)
    local field_name, i = base_name, 1
    while used_names[field_name] do
      i = i + 1
      field_name = base_name .. i
    end
    used_names[field_name] = true

    table.insert(struct_def.fields, {
      name = field_name,
      type = render(field.shape, base_name, candidate, out),
      json_tag = string.format('`json:"%s%s"`', key, field.optional and out.omit_option or ""),
    })
  end

  return candidate
end

function render(shape, name, parent, out)
  if not shape or shape.kind == "null" or shape.kind == "any" then
    return out.any_type
  end
  if shape.kind == "array" then
    return "[]" .. render(shape.elem, name, parent, out)
  end

  if shape.kind == "object" and is_map(shape) then
    -- A nil map already holds null, so no pointer is necessary.
    return "map[string]" .. render(map_value_shape(shape), name, parent, out)
  end

  local go_type = shape.kind
  if go_type == "object" then
    go_type = declare_struct(shape, name, parent, out)
  else
    local package_name = go_type:match("^(%a+)%.")
    if package_name then
      out.packages[package_name] = true
    end
  end
  return (shape.nullable and "*" or "") .. go_type
end

-- gofmt aligns by characters, not by bytes.
local function calculate_max_widths(fields)
  local max_name = 0
  local max_type = 0

  for _, field in ipairs(fields) do
    max_name = math.max(max_name, vim.fn.strchars(field.name))
    max_type = math.max(max_type, vim.fn.strchars(field.type))
  end

  return max_name, max_type
end

local function generate_struct_string(struct_def)
  local lines = {}
  table.insert(lines, string.format("type %s struct {", struct_def.name))

  if #struct_def.fields > 0 then
    local max_name, max_type = calculate_max_widths(struct_def.fields)

    for _, field in ipairs(struct_def.fields) do
      local padded_name = field.name .. string.rep(" ", max_name - vim.fn.strchars(field.name))
      local padded_type = field.type .. string.rep(" ", max_type - vim.fn.strchars(field.type))
      table.insert(lines, string.format("\t%s %s %s", padded_name, padded_type, field.json_tag))
    end
  end

  table.insert(lines, "}")
  return table.concat(lines, "\n")
end

-- vim.fn.json_decode gives the same Lua number for 10 and 10.0, so mark floats before decoding.
local function mark_floats(json)
  local parts = {}
  local i = 1

  while i <= #json do
    local quote = json:find('"', i, true) or #json + 1
    local outside = json:sub(i, quote - 1):gsub("%-?%d+[%.eE][%d%.eE+-]*", "0.5")
    table.insert(parts, outside)

    local j = quote + 1
    while j <= #json and json:sub(j, j) ~= '"' do
      j = j + (json:sub(j, j) == "\\" and 2 or 1)
    end
    table.insert(parts, json:sub(quote, j))
    i = j + 1
  end

  return table.concat(parts)
end

-- Returns the Go source, an error message, and the packages that the source must import.
-- go_version is a string such as "1.22". It defaults to the latest Go.
function M.convert(json_string, top_level_name, go_version)
  local ok, decoded = pcall(vim.fn.json_decode, json_string)
  if not ok then
    return nil, "Invalid JSON: " .. tostring(decoded)
  end

  if type(decoded) ~= "table" then
    return nil, "JSON must be an object or array"
  end

  top_level_name = utils.to_exported_name(top_level_name or "Response")

  local minor = go_minor(go_version)
  local shape = shape_of(vim.fn.json_decode(mark_floats(json_string)), minor >= 27)
  local out = {
    structs = {},
    signatures = {},
    packages = {},
    any_type = minor >= 18 and "any" or "interface{}",
    omit_option = minor >= 24 and ",omitzero" or ",omitempty",
  }
  local parts = {}

  if shape.kind == "array" and shape.elem and shape.elem.kind == "object" and not is_map(shape.elem) then
    shape = shape.elem
  end

  if shape.kind == "object" and not is_map(shape) then
    declare_struct(shape, top_level_name, "", out)
  else
    out.signatures[top_level_name] = "top level"
    table.insert(parts, "type " .. top_level_name .. " " .. render(shape, top_level_name .. "Value", top_level_name, out))
  end

  for _, struct_def in ipairs(out.structs) do
    table.insert(parts, generate_struct_string(struct_def))
  end

  return table.concat(parts, "\n\n"), nil, sorted_keys(out.packages)
end

return M
