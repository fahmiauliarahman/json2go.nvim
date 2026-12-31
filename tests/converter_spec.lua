local converter = require("json2go.converter")

describe("json2go.converter", function()
  describe("convert", function()
    it("converts simple JSON object", function()
      local json = '{"name": "John", "age": 30}'
      local result, err = converter.convert(json, "Person")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Person struct") ~= nil)
      assert.is_true(result:find("Name") ~= nil)
      assert.is_true(result:find("Age") ~= nil)
      assert.is_true(result:find("string") ~= nil)
      assert.is_true(result:find("int64") ~= nil)
    end)

    it("converts nested JSON object", function()
      local json = '{"user": {"name": "John", "email": "john@example.com"}}'
      local result, err = converter.convert(json, "Response")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Response struct") ~= nil)
      assert.is_true(result:find("type User struct") ~= nil)
      assert.is_true(result:find("User User") ~= nil)
    end)

    it("converts deeply nested JSON", function()
      local json = '{"data": {"info": {"details": {"value": "test"}}}}'
      local result, err = converter.convert(json, "Root")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Root struct") ~= nil)
      assert.is_true(result:find("type Data struct") ~= nil)
      assert.is_true(result:find("type Info struct") ~= nil)
      assert.is_true(result:find("type Details struct") ~= nil)
    end)

    it("handles arrays of primitives", function()
      local json = '{"tags": ["a", "b", "c"], "scores": [1, 2, 3]}'
      local result, err = converter.convert(json, "Item")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("%[%]string") ~= nil)
      assert.is_true(result:find("%[%]int64") ~= nil)
    end)

    it("handles arrays of objects", function()
      local json = '{"users": [{"name": "John"}, {"name": "Jane"}]}'
      local result, err = converter.convert(json, "Response")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("%[%]Users") ~= nil)
      assert.is_true(result:find("type Users struct") ~= nil)
    end)

    it("handles empty objects", function()
      local json = '{"metadata": {}}'
      local result, err = converter.convert(json, "Response")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Metadata struct") ~= nil)
    end)

    it("handles empty arrays", function()
      local json = '{"items": []}'
      local result, err = converter.convert(json, "Response")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("%[%]any") ~= nil)
    end)

    it("preserves json tags", function()
      local json = '{"firstName": "John", "lastName": "Doe"}'
      local result, err = converter.convert(json, "Person")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find('json:"firstName"') ~= nil)
      assert.is_true(result:find('json:"lastName"') ~= nil)
    end)

    it("converts field names to PascalCase", function()
      local json = '{"user_id": "123", "created_at": "2024-01-01"}'
      local result, err = converter.convert(json, "Record")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("UserID") ~= nil)
      assert.is_true(result:find("CreatedAt") ~= nil)
    end)

    it("handles boolean values", function()
      local json = '{"active": true, "verified": false}'
      local result, err = converter.convert(json, "Status")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("bool") ~= nil)
    end)

    it("handles float values", function()
      local json = '{"price": 19.99, "tax": 0.08}'
      local result, err = converter.convert(json, "Price")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("float64") ~= nil)
    end)

    it("handles null values", function()
      local json = '{"value": null}'
      local result, err = converter.convert(json, "Data")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("Value any") ~= nil)
    end)

    it("returns error for invalid JSON", function()
      local json = "not valid json"
      local result, err = converter.convert(json, "Test")

      assert.is_nil(result)
      assert.is_not_nil(err)
      assert.is_true(err:find("Invalid JSON") ~= nil)
    end)

    it("returns error for non-object JSON", function()
      local json = '"just a string"'
      local result, err = converter.convert(json, "Test")

      assert.is_nil(result)
      assert.is_not_nil(err)
    end)

    it("uses default struct name when not provided", function()
      local json = '{"name": "test"}'
      local result, err = converter.convert(json, nil)

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Response struct") ~= nil)
    end)

    it("converts struct name to PascalCase", function()
      local json = '{"name": "test"}'
      local result, err = converter.convert(json, "my_struct")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type MyStruct struct") ~= nil)
    end)

    it("main struct comes first in output", function()
      local json = '{"nested": {"value": "test"}}'
      local result, err = converter.convert(json, "Main")

      assert.is_nil(err)
      assert.is_not_nil(result)

      local main_pos = result:find("type Main struct")
      local nested_pos = result:find("type Nested struct")

      assert.is_not_nil(main_pos)
      assert.is_not_nil(nested_pos)
      assert.is_true(main_pos < nested_pos)
    end)

    it("handles the example from README", function()
      local json = [[{
        "originalExternalId": "merchant-x-external-id",
        "originalPartnerReferenceNo": "merchant-order-id",
        "partnerRefundNo": "merchant-refund-no",
        "originalReferenceNo": "gopay-order-id",
        "userId": "gopay-order-id",
        "refundAmount": {
          "value": "10000.00",
          "currency": "IDR"
        },
        "reason": "some-reason",
        "additionalInfo": {
          "paymentProviderMetadata": {}
        }
      }]]

      local result, err = converter.convert(json, "Response")

      assert.is_nil(err)
      assert.is_not_nil(result)

      -- Check main struct
      assert.is_true(result:find("type Response struct") ~= nil)

      -- Check nested structs
      assert.is_true(result:find("type RefundAmount struct") ~= nil)
      assert.is_true(result:find("type AdditionalInfo struct") ~= nil)
      assert.is_true(result:find("type PaymentProviderMetadata struct") ~= nil)

      -- Check field naming (ID should be capitalized)
      assert.is_true(result:find("OriginalExternalID") ~= nil)
      assert.is_true(result:find("UserID") ~= nil)

      -- Check json tags preserved
      assert.is_true(result:find('json:"originalExternalId"') ~= nil)
      assert.is_true(result:find('json:"userId"') ~= nil)
    end)

    it("handles JSON arrays at top level", function()
      local json = '[{"name": "item1"}, {"name": "item2"}]'
      local result, err = converter.convert(json, "Items")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Items struct") ~= nil)
    end)

    it("handles arrays of primitives at top level", function()
      local json = '[1, 2, 3]'
      local result, err = converter.convert(json, "Numbers")

      assert.is_nil(err)
      assert.is_not_nil(result)
      assert.is_true(result:find("type Numbers %[%]int64") ~= nil)
    end)

    local function output(json, name)
      local result, err = converter.convert(json, name or "Root")
      assert.is_nil(err)
      return result
    end

    it("merges the fields of all objects in an array", function()
      local result = output('{"items": [{"id": 1, "note": null, "price": 2}, {"id": 2, "note": "x", "price": 2.5, "tag": "a"}]}')

      assert.are.equal(table.concat({
        "type Root struct {",
        '\tItems []Items `json:"items"`',
        "}",
        "",
        "type Items struct {",
        '\tID    int64   `json:"id"`',
        '\tNote  *string `json:"note"`',
        '\tPrice float64 `json:"price"`',
        '\tTag   string  `json:"tag,omitzero"`',
        "}",
      }, "\n"), result)
    end)

    it("uses any for values with conflicting types", function()
      assert.are.equal("type Root []any", output('[1, "a"]'))
      assert.are.equal("type Root []*int64", output('[1, null]'))
    end)

    it("gives different types to different objects with the same key", function()
      local result = output('{"a": {"meta": {"x": 1}}, "b": {"meta": {"y": "s"}}}')

      assert.is_not_nil(result:find("Meta Meta `json", 1, true))
      assert.is_not_nil(result:find("Meta BMeta `json", 1, true))
      assert.is_not_nil(result:find("type BMeta struct", 1, true))
    end)

    it("shares one type between identical objects", function()
      local result = output('{"a": {"meta": {"x": 1}}, "b": {"meta": {"x": 2}}}')
      local _, count = result:gsub("type Meta struct", "")

      assert.are.equal(1, count)
      assert.is_nil(result:find("BMeta", 1, true))
    end)

    it("does not create a recursive type for data.data", function()
      local result = output('{"data": {"data": {"id": 1}}}')

      assert.is_not_nil(result:find("Data DataData `json", 1, true))
      assert.is_not_nil(result:find("type DataData struct", 1, true))
    end)

    it("creates valid exported field names", function()
      local result = output('{"2fa": true, "@type": "x", "$": 1, "userId": 1, "user_id": 2}')

      assert.is_not_nil(result:find('Field2fa +bool +`json:"2fa"`'))
      assert.is_not_nil(result:find('Type +string +`json:"@type"`'))
      assert.is_not_nil(result:find('Field +int64 +`json:"$"`'))
      assert.is_not_nil(result:find('UserID +int64 +`json:"userId"`'))
      assert.is_not_nil(result:find('UserID2 +int64 +`json:"user_id"`'))
    end)

    it("keeps float64 for numbers written with a decimal point or exponent", function()
      local result = output('{"a": 10.0, "b": 1e3, "c": 10, "d": "10.0 \\" 1.5"}')

      assert.is_not_nil(result:find('A +float64'))
      assert.is_not_nil(result:find('B +float64'))
      assert.is_not_nil(result:find('C +int64'))
      assert.is_not_nil(result:find('D +string'))
    end)

    it("returns the packages that the types need", function()
      local _, _, imports = converter.convert(
        '{"at": "2024-01-15T10:30:00Z", "id": "f81d4fae-7dec-11d0-a765-00a0c91e6bf6"}',
        "Root"
      )

      assert.are.same({ "time", "uuid" }, imports)
    end)

    it("uses a map for keys that a json tag cannot hold", function()
      for _, key in ipairs({ "a,b", "a\\b", "a'b", 'a"b', "a`b", "a\nb", "-", "" }) do
        local json = vim.json.encode({ [key] = 1 })
        assert.are.equal("type Root map[string]int64", output(json), json)
      end
    end)

    it("uses a map for a nested object or array item with such a key", function()
      local result = output('{"m": {"a,b": 1, "c": "x"}, "n": {"-": {"id": 1}}}')

      assert.is_not_nil(result:find('M +map%[string%]any +`json:"m"`'))
      assert.is_not_nil(result:find('N +map%[string%]N +`json:"n"`'))
      assert.is_not_nil(result:find("type N struct", 1, true))
      assert.are.equal("type Root []map[string]int64", output('[{"a,b": 1}]'))
    end)

    it("removes symbols and emoji from field names", function()
      local result = output('{"\240\159\152\128 mood": 1, "caf\195\169\226\128\148x": 2}')

      assert.is_not_nil(result:find("\tMood ", 1, true))
      assert.is_not_nil(result:find("\tCaf\195\169X ", 1, true))
    end)
  end)

  describe("go version", function()
    local json = '{"u": [{"id": "f81d4fae-7dec-11d0-a765-00a0c91e6bf6", "n": null}, {}]}'

    local function types(version)
      local result, err, packages = converter.convert(json, "Root", version)
      assert.is_nil(err)
      return result, packages
    end

    local function has_field(result, name, go_type, tag)
      local pattern = "\t" .. name .. " +" .. vim.pesc(go_type) .. ' +`json:"' .. tag .. '"`'
      assert.is_not_nil(result:find(pattern), result)
    end

    it("uses the latest features when the version is not known or is new", function()
      for _, version in ipairs({ false, "1.27", "1.27.5", "1.30" }) do
        local result, packages = types(version or nil)
        has_field(result, "ID", "uuid.UUID", "id,omitzero")
        has_field(result, "N", "any", "n,omitzero")
        assert.are.same({ "uuid" }, packages)
      end
    end)

    it("uses string for a UUID before 1.27", function()
      local result, packages = types("1.24")
      has_field(result, "ID", "string", "id,omitzero")
      assert.are.same({}, packages)
    end)

    it("uses omitempty before 1.24", function()
      has_field(types("1.23"), "ID", "string", "id,omitempty")
    end)

    it("uses interface{} before 1.18", function()
      has_field(types("1.17"), "N", "interface{}", "n,omitempty")
      assert.are.equal("type Root []interface{}", converter.convert("[]", "Root", "1.17"))
    end)
  end)
end)
