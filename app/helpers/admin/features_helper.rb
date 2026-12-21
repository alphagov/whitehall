module Admin::FeaturesHelper
  def featurable_offsite_links_for_feature_list(featurable_offsite_links, feature_list)
    @featurable_offsite_links_for_feature_list ||= featurable_offsite_links.reject do |link|
      feature_list.features.current.detect do |feature|
        feature.offsite_link == link
      end
    end
  end

  def featurable_editions_for_feature_list(editions, feature_list)
    @featurable_editions_for_feature_list ||= begin
      currently_featured_document_ids = feature_list.features.current.pluck(:document_id)
      editions
        .reject { |ed| currently_featured_document_ids.include?(ed.document_id) }
        .select { |ed| ed.translations.any? { |translation| translation.locale.to_s == feature_list.locale.to_s } }
        .map { |ed| LocalisedModel.new(ed, feature_list.locale) }
    end
  end

  # The paginator's count includes editions that are already featured, as
  # they're only filtered out in Ruby. When everything fits on a single page we
  # can count the filtered editions exactly, so the tally matches the results.
  def featurable_editions_total_count(paginator, featurable_editions)
    return featurable_editions.size if paginator.total_pages <= 1

    paginator.total_count
  end

  def feature_published_on(feature)
    if feature.document&.live_edition.present?
      localize(feature.document.live_edition.major_change_published_at.to_date)
    elsif feature.offsite_link.present?
      (localize(feature.offsite_link.date.to_date) if feature.offsite_link.date) || ""
    else
      ""
    end
  end
end
