class ConfigurableDocumentType
  attr_reader :key, :description, :schema, :settings

  CONTENT_BLOCKS = {
    "default_string" => ConfigurableContentBlocks::DefaultString,
    "default_textarea" => ConfigurableContentBlocks::DefaultTextarea,
    "govspeak" => ConfigurableContentBlocks::Govspeak,
    "default_date" => ConfigurableContentBlocks::DefaultDate,
    "default_select" => ConfigurableContentBlocks::DefaultSelect,
    "default_object" => ConfigurableContentBlocks::DefaultObject,
    "default_array" => ConfigurableContentBlocks::DefaultArray,
    "default_checkboxes" => ConfigurableContentBlocks::DefaultCheckboxes,
    "ordered_select_with_search_tagging" => ConfigurableContentBlocks::OrderedSelectWithSearchTagging,
    "select_with_search_tagging" => ConfigurableContentBlocks::SelectWithSearchTagging,
  }.freeze

  @types_mutex = Mutex.new

  def self.types
    return @types if @types

    @types_mutex.synchronize do
      return @types if @types

      @types = Dir.glob("app/models/configurable_document_types/*.json").each_with_object({}) do |filename, hash|
        data = JSON.parse(File.read(filename))
        hash[data["key"]] = data
      end
    end
  end

  def self.setup_test_types(test_types)
    @types = test_types
  end

  def self.find(type_key)
    if type_key.nil?
      raise NotFoundError, "No document type specified"
    elsif !types.key?(type_key)
      raise NotFoundError, "No document type found for '#{type_key}'"
    end

    new(types[type_key])
  end

  def self.find_by_base_path_prefix(prefix)
    all.filter { |t| t.settings["base_path_prefix"] == prefix }
  end

  def self.all
    types.values.map { |type| new(type) }
  end

  def self.all_keys
    types.keys
  end

  def self.where_group(group)
    return all if group == "all"

    all.filter { |t| t.settings["configurable_document_group"] == group }
  end

  def self.convertible_from(current_type_key)
    available_types = []
    if (group = ConfigurableDocumentType.find(current_type_key).settings["configurable_document_group"])
      available_types = ConfigurableDocumentType.where_group(group)
        .reject { |type| type.key == current_type_key }
    end
    available_types
  end

  def initialize(type)
    @key = type["key"]
    @title = type["title"]
    @new_document_label = type["new_document_label"]
    @description = type["description"]
    @forms = type["forms"] || {}
    @presenters = type["presenters"] || {}
    @schema = type["schema"]
    @settings = type["settings"]
  end

  def label
    @title
  end

  def new_document_label
    @new_document_label || label
  end

  def properties
    @schema["attributes"] || {}
  end

  def form(key = nil)
    return nil if @forms.empty?

    if key
      @forms[key]
    else
      # This 'else' is for the 'translations' page where all fields are displayed together
      # (No tabular interface)
      fields = @forms.except(*hardcoded_tabs.pluck("id")).reduce({}) do |acc, (_form_key, form_value)|
        acc.merge(form_value["fields"])
      end
      {
        "fields" => fields,
      }
    end
  end

  def form_keys
    @forms.keys - hardcoded_tabs.pluck("id")
  end

  def presenter(key)
    @presenters[key]
  end

  def dynamic_tabs
    @dynamic_tabs ||= @forms.filter_map do |id, form|
      { "id" => id, "label" => form["label"] } if form["dynamic"]
    end
  end

  def hardcoded_tabs
    @hardcoded_tabs ||= @forms.filter_map do |id, form|
      { "id" => id, "hardcoded_tab" => form["hardcoded_tab"] } if form["hardcoded_tab"]
    end
  end

  def hardcoded_tab?(name)
    hardcoded_tabs.any? { |tab| tab["hardcoded_tab"] == name }
  end

  def ordered_tabs
    @ordered_tabs ||= (hardcoded_tabs + dynamic_tabs).sort_by { |tab| @forms.keys.index(tab["id"]) }
  end

  def title_for_attribute(attribute)
    segments = attribute.split(".").reject { |s| s.match?(/\A\d+\z/) }
    find_field_title(form, segments)
  end

  def schema_for_fields(field_keys)
    field_keys = field_keys.map(&:to_s)

    {
      "attributes" => (@schema["attributes"] || {}).slice(*field_keys),
      "validations" => validations_for_fields(field_keys),
    }
  end

  def allowed_child_document_types
    @settings["allowed_child_document_types"] || []
  end

  def allows_child_document_type?(document_type_key)
    allowed_child_document_types.any? { |type| type["document_type"] == document_type_key }
  end

  def requires_parent?
    @settings["requires_parent"] == true
  end

  class NotFoundError < StandardError
  end

private

  def find_field_title(config, segments)
    return config["title"] if segments.empty?
    return nil unless config["fields"]

    config["fields"].each_value do |field|
      path = Array(field["attribute_path"]) - %w[block_content]
      next if path.empty? || segments.first(path.length) != path

      result = find_field_title(field, segments.drop(path.length))
      return result if result
    end

    nil
  end

  def validations_for_fields(field_keys)
    (@schema["validations"] || {}).each_with_object({}) do |(validation_name, options), result|
      matching_attributes = Array(options["attributes"]) & field_keys
      next if matching_attributes.empty?

      result[validation_name] = options.merge("attributes" => matching_attributes)
    end
  end
end
