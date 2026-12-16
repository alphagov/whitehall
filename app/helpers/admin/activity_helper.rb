module Admin::ActivityHelper
  def activity_item(entry)
    edition = case entry.record
              when Version then entry.record.item
              when EditorialRemark then entry.record.edition
              end

    return entry.record.try(:content_id) unless edition

    # The title of an access-limited edition is itself restricted, so only say which edition it is.
    text = edition.access_limited? ? "Access-limited edition ##{edition.id}" : edition.title
    link_to(text, admin_edition_path(edition), class: "govuk-link")
  end
end
