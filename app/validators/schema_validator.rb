require "json_schemer"

class SchemaValidator
  attr_reader :errors, :schema

  NON_BLOCK_CONTENT_FIELDS = %w[ministerial_role_appointments topical_event_documents world_locations lead_organisations supporting_organisations worldwide_organisations].freeze

  def initialize(document)
    @document = document

    schema_path = Rails.root.join("public/configurable-document-type.schema.json")
    @schema = JSON.parse(File.read(schema_path))

    @schema_validator = JSONSchemer.schema(schema)

    @errors = []
  end

  def self.for(document)
    new(document).call
  end

  def call
    validate
  end

  def validate
    @errors += @schema_validator.validate(@document).to_a.map { |e| e["error"] }

    @errors += [
      all_schema_attributes_used_in_form_fields?,
      all_form_fields_used_in_schema_attributes?,
      all_validation_properties_defined_in_schema?,
      all_required_fields_have_presence_validation?,
    ].compact
  end

private

  def all_validation_properties_defined_in_schema?
    no_exclusive_keys(validation_properties, schema_attributes, proc { |keys| "Schema has properties #{keys} in validators that are not defined in schema attributes" })
  end

  def all_schema_attributes_used_in_form_fields?
    no_exclusive_keys(schema_attributes, form_fields, proc { |keys| "Schema has schema attributes #{keys} that are not used in the forms attribute" })
  end

  def all_form_fields_used_in_schema_attributes?
    no_exclusive_keys(form_fields.difference(NON_BLOCK_CONTENT_FIELDS), schema_attributes, proc { |keys| "Schema has form fields #{keys} that are not defined in schema attributes" })
  end

  def all_required_fields_have_presence_validation?
    no_exclusive_keys(required_form_fields.difference(NON_BLOCK_CONTENT_FIELDS), presence_validation_properties, proc { |keys| "Forms have required fields #{keys} that do not have presence validation defined" })
  end

  def no_exclusive_keys(target_list, comparison_list, message)
    exclusive_keys = (target_list - comparison_list) + (comparison_list - target_list)
    message.call((target_list & exclusive_keys).join(", ")) if (target_list & exclusive_keys).any?
  end

  def validation_properties
    attributes = (@document["schema"]["validations"] || {})&.values&.flat_map { |validator| validator["attributes"] }

    attributes.flat_map do |attribute|
      if !schema_attributes.include?(attribute) && @document["schema"]["validations"].dig(attribute, "fields").present?
        @document["schema"]["validations"][attribute]["fields"].values
      else
        attribute
      end
    end
  end

  def presence_validation_properties
    (@document["schema"]["validations"] || {})
      &.select { |key, _| key == "presence" }
      &.values
      &.flat_map { |validator| validator["attributes"] }
  end

  def schema_attributes
    obj_dig(@document, "attributes", %w[schema])
  end

  def required_form_fields
    required_paths = []
    (@document["forms"] || [])&.keys&.flat_map do |key|
      next [] if @document.dig("forms", key, "hardcoded_tab") # hardcoded tabs have no fields

      obj_dig(@document, "fields", ["forms", key]) do |parent_obj, path|
        if parent_obj.present? && parent_obj["required"]
          required_paths << path.last
        end
      end
    end
    required_paths
  end

  def form_fields
    (@document["forms"] || [])&.keys&.flat_map do |key|
      next [] if @document.dig("forms", key, "hardcoded_tab") # hardcoded tabs have no fields

      obj_dig(@document, "fields", ["forms", key])
    end
  end

  def obj_dig(obj, attr, keys, &visitor)
    dig_keys = obj.dig(*keys + [attr])&.keys

    return keys.last if dig_keys.nil?

    dig_keys.flat_map do |dig_key|
      path = keys + [attr, dig_key]
      object_node = obj.dig(*path)

      # If a visitor was passed, call it with the object node and path so that it can collect information
      visitor.presence&.call(object_node, path)

      obj_dig(obj, attr, path, &visitor)
    end
  end
end
