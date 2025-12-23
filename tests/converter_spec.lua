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
      assert.is_true(result:find("%[%]interface{}") ~= nil)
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
      assert.is_true(result:find("interface{}") ~= nil)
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
  end)
end)
