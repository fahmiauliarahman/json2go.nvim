local utils = require("json2go.utils")

local M = {}

local collected_structs = {}

local function get_struct_name(key)
  return utils.to_pascal_case(key)
end

local function get_field_name(key)
  return utils.to_pascal_case(key)
end

local function infer_array_type(arr, field_key)
  if #arr == 0 then
    return "[]interface{}"
  end

  local first = arr[1]
  local first_type = utils.infer_go_type(first)

  if first_type == "object" then
    local struct_name = get_struct_name(field_key)
    M.process_object(first, struct_name)
    return "[]" .. struct_name
  elseif first_type == "array" then
    return "[]" .. infer_array_type(first, field_key)
  else
    return "[]" .. first_type
  end
end

function M.process_object(obj, struct_name)
  if not obj or type(obj) ~= "table" or vim.islist(obj) then
    return
  end

  local fields = {}

  local keys = {}
  for k, _ in pairs(obj) do
    table.insert(keys, k)
  end
  table.sort(keys)

  for _, key in ipairs(keys) do
    local value = obj[key]
    local field_name = get_field_name(key)
    local go_type = utils.infer_go_type(value)
    local json_tag = string.format('`json:"%s"`', key)

    if go_type == "object" then
      local nested_struct_name = get_struct_name(key)
      M.process_object(value, nested_struct_name)
      go_type = nested_struct_name
    elseif go_type == "array" then
      go_type = infer_array_type(value, key)
    end

    table.insert(fields, {
      name = field_name,
      type = go_type,
      json_tag = json_tag,
    })
  end

  table.insert(collected_structs, {
    name = struct_name,
    fields = fields,
  })
end

local function calculate_max_widths(fields)
  local max_name = 0
  local max_type = 0

  for _, field in ipairs(fields) do
    max_name = math.max(max_name, #field.name)
    max_type = math.max(max_type, #field.type)
  end

  return max_name, max_type
end

local function generate_struct_string(struct_def)
  local lines = {}
  table.insert(lines, string.format("type %s struct {", struct_def.name))

  if #struct_def.fields > 0 then
    local max_name, max_type = calculate_max_widths(struct_def.fields)

    for _, field in ipairs(struct_def.fields) do
      local padded_name = field.name .. string.rep(" ", max_name - #field.name)
      local padded_type = field.type .. string.rep(" ", max_type - #field.type)
      table.insert(lines, string.format("\t%s %s %s", padded_name, padded_type, field.json_tag))
    end
  end

  table.insert(lines, "}")
  return table.concat(lines, "\n")
end

function M.convert(json_string, top_level_name)
  collected_structs = {}

  local ok, decoded = pcall(vim.fn.json_decode, json_string)
  if not ok then
    return nil, "Invalid JSON: " .. tostring(decoded)
  end

  if type(decoded) ~= "table" then
    return nil, "JSON must be an object or array"
  end

  top_level_name = top_level_name or "Response"
  if not utils.is_valid_go_identifier(top_level_name) then
    top_level_name = utils.sanitize_identifier(top_level_name)
  end
  top_level_name = utils.to_pascal_case(top_level_name)

  if vim.islist(decoded) then
    if #decoded > 0 and type(decoded[1]) == "table" and not vim.islist(decoded[1]) then
      M.process_object(decoded[1], top_level_name)
    else
      return "type " .. top_level_name .. " " .. infer_array_type(decoded, top_level_name), nil
    end
  else
    M.process_object(decoded, top_level_name)
  end

  local result_parts = {}
  local seen = {}

  -- Iterate in reverse to get main struct first, then nested structs
  for i = #collected_structs, 1, -1 do
    local struct_def = collected_structs[i]
    if not seen[struct_def.name] then
      seen[struct_def.name] = true
      table.insert(result_parts, generate_struct_string(struct_def))
    end
  end

  return table.concat(result_parts, "\n\n"), nil
end

return M
