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

-- Go accepts only letters and digits in names. Lua has no Unicode classes, so this takes
-- characters that have a letter case, and the kana, CJK and Hangul ranges.
local function is_letter(char)
  if vim.fn.toupper(char) ~= vim.fn.tolower(char) then
    return true
  end
  local code = vim.fn.char2nr(char)
  return (code >= 0x3041 and code <= 0x3096)
    or (code >= 0x30a1 and code <= 0x30fa)
    or (code >= 0x30fc and code <= 0x30ff)
    or (code >= 0x3400 and code <= 0x4dbf)
    or (code >= 0x4e00 and code <= 0x9fff)
    or (code >= 0xac00 and code <= 0xd7a3)
end

function M.split_words(str)
  local words = {}
  local current_word = ""

  -- Each match is one UTF-8 character.
  for char in str:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local is_upper = char:match("%u")
    local is_separator
    if #char == 1 then
      is_separator = not char:match("%w")
    else
      is_separator = not is_letter(char)
    end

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

return M
