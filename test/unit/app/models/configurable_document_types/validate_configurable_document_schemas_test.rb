require "test_helper"

class ValidateConfigurableDocumentSchemasTest < ActiveSupport::TestCase
  extend Minitest::Spec::DSL

  describe "SchemaValidator" do
    let(:document) { JSON.parse(File.read("test/fixtures/test_schema.json")) }

    before do
      assert SchemaValidator.for(document).empty?
    end

    it "validates that all configurable document schemas are valid according to the schema" do
      document_type_files = Dir.glob(Rails.root.join("app/models/configurable_document_types/*.json"))

      document_type_files.each do |file_path|
        document = JSON.parse(File.read(file_path))

        errors = SchemaValidator.for(document)

        assert errors.empty?, "Schema validation errors for #{File.basename(file_path)}:\n#{errors.join("\n")}"
      end
    end

    it "validates that the test_configurable_document_type.json fixture is valid" do
      document_type = JSON.parse(File.read("features/fixtures/test_configurable_document_type.json"))
      errors = SchemaValidator.for(document_type)

      assert errors.empty?, "Schema validation errors for #{document_type['key']}:\n#{errors.join("\n")}"
    end

    it "validates that the test_configurable_document_type_group.json fixtures are valid" do
      document_types = JSON.parse(File.read("features/fixtures/test_configurable_document_type_group.json"))
      document_types.each do |document_type|
        errors = SchemaValidator.for(document_type)

        assert errors.empty?, "Schema validation errors for #{document_type['key']}:\n#{errors.join("\n")}"
      end
    end

    context "root level mandatory fields" do
      %w[title description].each do |key|
        it "will cause a validation error if not defined" do
          document.delete(key)
          assert_equal SchemaValidator.for(document).first, "object at root is missing required properties: #{key}"
        end
      end
    end

    context "within `forms`" do
      it "is valid when a form declares a known `hardcoded_tab` instead of `fields`" do
        document["forms"]["images"] = { "hardcoded_tab" => "images" }
        assert SchemaValidator.for(document).empty?
      end

      it "is invalid when `hardcoded_tab` is not a known tab" do
        document["forms"]["images"] = { "hardcoded_tab" => "not_a_tab" }
        assert_not SchemaValidator.for(document).empty?
      end

      it "is invalid when a form declares neither `fields` nor `hardcoded_tab`" do
        document["forms"]["empty"] = { "label" => "Empty" }
        assert_includes SchemaValidator.for(document), "object at `/forms/empty` is missing required properties: fields"
      end

      it "is invalid when a form declares both `fields` and `hardcoded_tab`" do
        document["forms"]["both"] = { "hardcoded_tab" => "images", "fields" => {} }
        assert_includes SchemaValidator.for(document), "value at `/forms/both` does not match exactly one `oneOf` schema"
      end
    end

    context "within `settings`" do
      %w[configurable_document_group publishing_api_schema_name publishing_api_document_type rendering_app].each do |key|
        it "validates `#{key}` has been assigned an enum value defined in the schema" do
          document["settings"][key] = "not a valid enum value"
          validator = SchemaValidator.new(document)
          enum = validator.schema["properties"]["settings"]["properties"][key]["enum"]
          validator.validate
          assert_equal validator.errors.first, "value at `/settings/#{key}` is not one of: #{enum}"
        end
      end

      context "`base_path_prefix` has been set to a valid prefix" do
        %w[
          /government/history
          /government/news-articles
          /a
          /123
          /path-with-hyphens
          /path.with.dots
          /path/with/multiple/slashes
          /UPPERCASE
          /MixedCase
          /path-123.abc/def
          /government/world-location-news
        ].each do |valid_url|
          it "should be considered valid" do
            document["settings"]["base_path_prefix"] = valid_url
            assert SchemaValidator.for(document).empty?, "Schema should be valid if `settings.base_path_prefix` for valid URL `#{valid_url}`"
          end
        end

        it "should accept nulls" do
          document["settings"]["base_path_prefix"] = nil
          assert SchemaValidator.for(document).empty?, "Schema should be valid if `settings.base_path_prefix` is null"
        end

        [
          "government/history", # does not start with /
          "/", # has no characters after initial /
        ].each do |invalid_url|
          it "is not valid" do
            document["settings"]["base_path_prefix"] = invalid_url
            assert_equal SchemaValidator.for(document).first, "string at `settings/base_path_prefix` is not a valid URL"
          end
        end

        (%w[
          _underscore
          @email
          ?query
          #anchor
          %20encoded
          +plus
          (bracket)
        ] + [" space"]).each do |invalid_character|
          it "is invalid if it contains an invalid character" do
            document["settings"]["base_path_prefix"] += invalid_character
            assert_equal SchemaValidator.for(document).first, "string at `settings/base_path_prefix` is not a valid URL"
          end
        end
      end

      context "`allowed_child_document_types` has been set" do
        it "is valid when given an array of objects with a `document_type` key" do
          document["settings"]["allowed_child_document_types"] = [{ "document_type" => "some_child_type" }]
          assert SchemaValidator.for(document).empty?
        end

        it "is invalid when an item is missing the `document_type` key" do
          document["settings"]["allowed_child_document_types"] = [{}]
          assert_not SchemaValidator.for(document).empty?
        end

        it "is invalid when an item has additional properties" do
          # Remove this once we start supporting additional config in `allowed_child_document_types`
          document["settings"]["allowed_child_document_types"] = [{ "document_type" => "some_child_type", "max_children" => 1 }]
          assert_not SchemaValidator.for(document).empty?
        end
      end

      context "`features` has been set" do
        it "is valid when enabled with a `display_limit`" do
          document["settings"]["features"] = { "enabled" => true, "display_limit" => 6 }
          assert SchemaValidator.for(document).empty?
        end

        it "is invalid when enabled without a `display_limit`" do
          document["settings"]["features"] = { "enabled" => true }
          assert_equal SchemaValidator.for(document).first, "object at `/settings/features` is missing required properties: display_limit"
        end

        it "is valid when disabled without a `display_limit`" do
          document["settings"]["features"] = { "enabled" => false }
          assert SchemaValidator.for(document).empty?
        end

        it "is invalid when `display_limit` is less than 1" do
          document["settings"]["features"] = { "enabled" => true, "display_limit" => 0 }
          assert_not SchemaValidator.for(document).empty?
        end
      end
    end

    context "validating `schema`" do
      it "validates that all defined `attributes` are used within `forms`" do
        document["schema"]["attributes"]["extra_attribute"] = {
          "type" => "string",
        }
        assert_equal SchemaValidator.for(document).first, "Schema has schema attributes extra_attribute that are not used in the forms attribute"
      end

      it "validates that `validations` only reference fields that are defined in `attributes`" do
        document["schema"]["validations"] = {
          "presence" => {
            "attributes" => %w[extra_field],
          },
        }
        assert_equal SchemaValidator.for(document).first, "Schema has properties extra_field in validators that are not defined in schema attributes"
      end
    end

    context "validating `forms`" do
      it "validates that all defined `fields` are also defined in `schema`" do
        document["forms"]["documents"]["fields"]["extra_field"] = {
          "title" => "extra field",
          "description" => "an extra field",
          "block" => "govspeak",
          "attribute_path" => %w[block_content extra_field],
          "translatable" => true,
        }
        assert_equal SchemaValidator.for(document).first, "Schema has form fields extra_field that are not defined in schema attributes"
      end

      it "validates that all \"required\" fields have presence validation in the schema" do
        document["forms"]["documents"]["fields"]["body"]["required"] = true
        assert_equal SchemaValidator.for(document).first, "Forms have required fields body that do not have presence validation defined"
      end
    end
  end
end
