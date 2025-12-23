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
    local is_separator = char:match("[%s%-%_%.]")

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

function M.is_valid_go_identifier(str)
  if not str or str == "" then
    return false
  end
  return str:match("^[%a_][%w_]*$") ~= nil
end

function M.sanitize_identifier(str)
  if not str or str == "" then
    return "Field"
  end

  local sanitized = str:gsub("[^%w_]", "_")
  if sanitized:match("^%d") then
    sanitized = "_" .. sanitized
  end

  return sanitized
end

function M.infer_go_type(value)
  local vtype = type(value)

  if vtype == "nil" then
    return "interface{}"
  elseif vtype == "boolean" then
    return "bool"
  elseif vtype == "number" then
    if math.floor(value) == value then
      return "int64"
    else
      return "float64"
    end
  elseif vtype == "string" then
    if value:match("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") then
      return "time.Time"
    end
    return "string"
  elseif vtype == "table" then
    if vim.islist(value) then
      return "array"
    else
      return "object"
    end
  end

  return "interface{}"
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
