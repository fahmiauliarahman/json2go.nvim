local M = {}

-- Common acronyms that should be all uppercase in Go
local acronyms = {
  "id", "url", "uri", "api", "http", "https", "json", "xml", "html",
  "css", "sql", "tcp", "udp", "ip", "ftp", "smtp", "ssh", "ssl", "tls",
  "uuid", "guid", "cpu", "gpu", "ram", "rom", "os", "io", "ui", "ux",
  "db", "dto", "dao", "orm", "mvc", "mvp", "jwt", "oauth", "cdn", "dns",
  "aws", "gcp", "vm", "vpc", "arn", "iam", "eks", "ecs", "rds", "s3",
  "rpc", "grpc", "rest", "graphql", "pdf", "csv", "yaml", "toml",
}

local acronym_set = {}
for _, acr in ipairs(acronyms) do
  acronym_set[acr:lower()] = acr:upper()
end

function M.split_words(str)
  local words = {}
  local current_word = ""

  for i = 1, #str do
    local char = str:sub(i, i)
    local is_upper = char:match("%u")
    local is_lower = char:match("%l")
    local is_digit = char:match("%d")
    -- Bytes from 128 up are parts of UTF-8 letters, which Go accepts in names.
    local is_separator = char:match("[^%w\128-\255]")

    if is_separator then
      if #current_word > 0 then
        table.insert(words, current_word)
        current_word = ""
      end
    elseif is_upper then
      if #current_word > 0 and not current_word:match("^%u+$") then
        table.insert(words, current_word)
        current_word = char
      elseif #current_word > 1 and current_word:match("^%u+$") then
        table.insert(words, current_word:sub(1, -2))
        current_word = current_word:sub(-1) .. char
      else
        current_word = current_word .. char
      end
    else
      current_word = current_word .. char
    end
  end

  if #current_word > 0 then
    table.insert(words, current_word)
  end

  return words
end

function M.to_pascal_case(str)
  if not str or str == "" then
    return ""
  end

  local words = M.split_words(str)
  local result = {}

  for _, word in ipairs(words) do
    local lower_word = word:lower()
    if acronym_set[lower_word] then
      table.insert(result, acronym_set[lower_word])
    else
      table.insert(result, word:sub(1, 1):upper() .. word:sub(2):lower())
    end
  end

  return table.concat(result, "")
end

-- encoding/json ignores unexported fields, so a name must start with an uppercase letter.
function M.to_exported_name(str)
  local name = M.to_pascal_case(str)
  if not name:match("^%u") then
    name = "Field" .. name
  end
  return name
end

local function is_rfc3339(str)
  local rest = str:match("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d(.*)$")
  if not rest then
    return false
  end
  rest = rest:gsub("^%.%d+", "")
  return rest == "Z" or rest:match("^[+-]%d%d:%d%d$") ~= nil
end

local function is_uuid(str)
  local pattern = "^" .. table.concat({ ("%x"):rep(8), ("%x"):rep(4), ("%x"):rep(4), ("%x"):rep(4), ("%x"):rep(12) }, "%-") .. "$"
  return str:match(pattern) ~= nil
end

function M.infer_go_type(value)
  local vtype = type(value)

  if vtype == "nil" then
    return "any"
  elseif vtype == "boolean" then
    return "bool"
  elseif vtype == "number" then
    if math.floor(value) == value then
      return "int64"
    else
      return "float64"
    end
  elseif vtype == "string" then
    if is_rfc3339(value) then
      return "time.Time"
    end
    if is_uuid(value) then
      return "uuid.UUID"
    end
    return "string"
  elseif vtype == "table" then
    if vim.islist(value) then
      return "array"
    else
      return "object"
    end
  end

  return "any"
end

function M.trim(str)
  return str:match("^%s*(.-)%s*$")
end

function M.indent(str, level, indent_str)
  indent_str = indent_str or "\t"
  local prefix = string.rep(indent_str, level)
  return prefix .. str
end

return M
