class NationApplicabilityValidator < ActiveModel::Validator
  include Presenters::PublishingApi::NationApplicabilityHelper

  ALL_NATIONS = "all".freeze
  NATIONS = %w[england scotland wales northern_ireland].freeze
  VALID_VALUES = ([ALL_NATIONS] + NATIONS).freeze
  NATION_DEMONYMS = {
    "england" => "English",
    "scotland" => "Scottish",
    "wales" => "Welsh",
    "northern_ireland" => "Northern Irish",
  }.freeze

  def initialize(opts = {})
    @attributes = opts[:attributes]
    super
  end

  def validate(record)
    @attributes.each do |attribute_name|
      entries = cast_nation_applicability(record.send(attribute_name))
      nations = entries.map { |entry| entry["nation"] }

      if nations.empty?
        record.errors.add(
          attribute_name.to_sym,
          :blank,
          message: "- you must select whether this content applies to all UK nations or which nations it does not apply to",
        )
        next
      end

      if (nations - VALID_VALUES).any?
        record.errors.add(attribute_name.to_sym, :invalid_nation, message: "- contains an invalid nation")
      end

      if nations.include?(ALL_NATIONS) && nations.size > 1
        record.errors.add(attribute_name.to_sym, :incompatible_options, message: "- you cannot select all UK nations and also exclude nations")
      end

      if all_nations_excluded?(nations)
        record.errors.add(attribute_name.to_sym, :all_nations_excluded, message: "- a page must apply to at least one UK nation")
      end

      validate_alternative_urls(record, attribute_name, entries)
    end
  end

private

  def all_nations_excluded?(nations)
    NATIONS.all? { |nation| nations.include?(nation) }
  end

  def validate_alternative_urls(record, attribute_name, entries)
    entries.each do |entry|
      next unless NATIONS.include?(entry["nation"])

      url = entry["alternative_url"]
      next if url.blank?

      attribute = :"#{attribute_name}.#{entry['nation']}.alternative_url"
      message = build_error_message(entry["nation"])

      UriValidator.new(attributes: [attribute], message:).validate_each(record, attribute, url)
    end
  end

  def build_error_message(nation)
    "Enter a valid URL for corresponding #{NATION_DEMONYMS[nation]} content, starting with http:// or https://"
  end
end
