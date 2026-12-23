class StandardEdition < Edition
  include Edition::Identifiable
  include Edition::Images
  include ::Attachable
  include Edition::Featurable
  include Edition::AlternativeFormatProvider
  include Edition::RoleAppointments
  include Edition::TopicalEvents
  include Edition::WorldLocations
  include Edition::Organisations
  include Edition::WorldwideOrganisations
  include HasBlockContent
  include StandardEdition::LeadImage
  include StandardEdition::Taxon
  include StandardEdition::PublishingPrerequisites
  include StandardEdition::ChildDocument
  include StandardEdition::ParentDocument
  include StandardEdition::HasNavigation

  attr_accessor :current_tab_context

  validates :configurable_document_type, presence: true, inclusion: { in: -> { ConfigurableDocumentType.all_keys } }

  scope :with_news_article_document_type, -> { where(configurable_document_type: ConfigurableDocumentType.where_group("news_article").map(&:key)) }

  add_trait do
    def process_associations_after_draft_creation(edition)
      @edition.child_relationships.each do |relationship|
        new_relationship = edition.child_relationships.build(relationship.attributes.except("id", "parent_edition_id"))
        new_relationship.parent_edition = edition

        new_relationship.save!
      end
    end
  end

  def format_name
    type_instance.label.downcase
  end

  def display_type
    type_instance.label
  end

  def publishing_api_presenter
    PublishingApi::StandardEditionPresenter
  end

  def update_configurable_document_type(new_type_key)
    return false if !is_in_valid_state_for_type_conversion? ||
      ConfigurableDocumentType.convertible_from(configurable_document_type).none? { |type| type.key == new_type_key }

    self.configurable_document_type = new_type_key
    if save(validate: false)
      StandardEdition::HygieneEnforcer.new(self).cleanup!
      return true
    end
    false
  end

  def body_required?
    false
  end

  def body
    block_content["body"]
  end

  def body=(_)
    nil
  end

  def can_set_previously_published?
    type_instance.settings["backdating_enabled"]
  end

  def translatable?
    type_instance.settings["translations_enabled"]
  end

  def locale_can_be_changed?
    translatable? && translations.size <= 1
  end

  def allows_lead_image?
    type_instance.form_keys.include?("images")
  end

  def allows_image_attachments?
    type_instance.settings["images"]["enabled"]
  end

  def allows_file_attachments?
    type_instance.settings["file_attachments_enabled"]
  end

  def allows_features?
    type_instance.settings.dig("features", "enabled")
  end

  def featured_documents_display_limit
    type_instance.settings.dig("features", "display_limit")
  end

  def allows_child_documents?
    type_instance.allowed_child_document_types.any?
  end

  def can_be_associated_with_topical_events?
    field_paths.include?(ConfigurableContentBlocks::Path.new("topical_event_document_ids"))
  end

  def can_be_marked_political_by_publishers?
    type_instance.settings["history_mode_enabled"]
  end

  def change_note_required?
    return false unless type_instance.settings["send_change_history"]

    super
  end

  def base_path
    prefix = parent_edition ? live_or_latest_parent_edition.base_path : type_instance.settings["base_path_prefix"]
    "#{prefix}/#{slug}"
  end

  def type_instance
    ConfigurableDocumentType.find(configurable_document_type)
  end

  def group
    type_instance.settings["configurable_document_group"]
  end

  def organisation_association_enabled?
    field_paths.include?(ConfigurableContentBlocks::Path.new("lead_organisation_ids"))
  end

  def lead_organisation_association_required?
    required_field_paths.include?(ConfigurableContentBlocks::Path.new("lead_organisation_ids"))
  end

  def supporting_organisation_association_required?
    required_field_paths.include?(ConfigurableContentBlocks::Path.new("supporting_organisation_ids"))
  end

  def worldwide_organisation_association_required?
    required_field_paths.include?(ConfigurableContentBlocks::Path.new("worldwide_organisation_document_ids"))
  end

  def world_location_association_required?
    required_field_paths.include?(ConfigurableContentBlocks::Path.new("world_location_ids"))
  end

  def can_be_converted_to_another_type?
    return false if ConfigurableDocumentType.convertible_from(configurable_document_type).blank?

    is_in_valid_state_for_type_conversion?
  end

  def is_in_valid_state_for_type_conversion?
    %w[draft submitted rejected].include?(state)
  end

  def defines_tabs?
    type_instance.dynamic_tabs.any?
  end

  def valid_tab_key?(key)
    key == "documents" || type_instance.dynamic_tabs.any? { |tab| tab["id"] == key }
  end

  def default_tab
    "documents"
  end

  def permitted_image_usages
    type_instance.settings["images"]["usages"].each_with_object([]) do |(usage_key, config), result|
      kinds = config["kinds"].map { |kind_name| Whitehall.image_kinds[kind_name] }
      result << ImageUsage.new(key: usage_key, kinds:, **config.except("kinds"))
    end
  end

  def error_labels
    {}.tap do |labels|
      ConfigurableContentBlocks::DefaultObject.root_block_for(self, "documents").each do |block|
        # we only want labels for leaf fields, so do nothing if this field isn't one
        next if block.respond_to? :field_blocks

        labels[block.path.validation_error_attribute] = block.title
      end
    end
  end

  def error_field_order
    %w[title summary] + ConfigurableContentBlocks::DefaultObject
                          .root_block_for(self, "documents")
                          .each_leaf
                          .map { |block| block.path.validation_error_attribute }
  end

  def self.human_attribute_name(attribute, options = {})
    options[:base]&.type_instance&.title_for_attribute(attribute.to_s) || super
  end

  def invalid_tab_messages
    type_instance.form_keys.filter_map do |tab_key|
      tab_form = StandardEdition::TabForm.new(self, tab_key)
      unless tab_form.valid?(:publish)
        tab_label = type_instance.form(tab_key)["label"] || tab_key.humanize
        "#{tab_label} tab is invalid"
      end
    end
  end

private

  def live_or_latest_parent_edition
    parent_document = parent_edition.document
    publicly_visible? ? parent_document.live_edition : parent_document.latest_edition
  end

  def field_paths(&block)
    [].tap do |paths|
      ConfigurableContentBlocks::DefaultObject.root_block_for(self, "documents").each do |field|
        # we only want paths for leaf fields, so do nothing if this field isn't one
        next if field.respond_to? :field_blocks

        paths << field.path if !block_given? || block.call(field)
      end
    end
  end

  def required_field_paths
    field_paths { |field| field.required == true }
  end

  def string_for_slug
    title if primary_locale.to_sym == translation.locale
  end

  def current_tab_context_includes_field?(attribute_name)
    return true if current_tab_context.blank? # assume we are checking against the entire edition

    form = type_instance.form(current_tab_context)
    return true if form.nil?

    (form["fields"] || {}).any? do |_key, field|
      Array(field["attribute_path"]).include?(attribute_name)
    end
  end
end
