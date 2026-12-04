module PublishingApi
  class NavigationPresenter
    attr_reader :update_type

    def initialize(navigation_edition, update_type: nil)
      @navigation_edition = navigation_edition
      @update_type = update_type || "major"
    end

    delegate :content_id, to: :navigation_edition

    def content
      {
        title: navigation_edition.owner.title,
        schema_name: "shared_navigation",
        document_type: "shared_navigation",
        locale: I18n.locale.to_s,
        publishing_app: Whitehall::PublishingApp::WHITEHALL,
        update_type:,
        details: {
          ordered_navigation_items: child_content_ids.map { |content_id| { content_id: } },
        },
        links: {
          navigation_items: [navigation_edition.owner.content_id, *child_content_ids],
        },
      }
    end

  private

    attr_reader :navigation_edition

    def child_content_ids
      navigation_edition.navigation_items.map { |item| item.child_document.content_id }
    end
  end
end
