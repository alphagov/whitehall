require "test_helper"

class PublishingApi::NavigationPresenterTest < ActiveSupport::TestCase
  setup do
    @landing_page = create(:draft_standard_edition, title: "Pathways to Growth")
    @navigation = create(:navigation)
    @navigation_edition = create(:navigation_edition, navigation: @navigation, edition: @landing_page)

    @first_child = create(:document)
    @second_child = create(:document)
    create(:navigation_item, navigation_edition: @navigation_edition, child_document: @first_child)
    create(:navigation_item, navigation_edition: @navigation_edition, child_document: @second_child)

    @presenter = PublishingApi::NavigationPresenter.new(@navigation_edition)
  end

  test "uses the navigation's content_id" do
    assert_equal @navigation.content_id, @presenter.content_id
  end

  test "presents a non-renderable shared_navigation content item" do
    expected_content = {
      title: "Pathways to Growth",
      schema_name: "shared_navigation",
      document_type: "shared_navigation",
      locale: "en",
      publishing_app: Whitehall::PublishingApp::WHITEHALL,
      update_type: "major",
      details: {
        ordered_navigation_items: [
          { content_id: @first_child.content_id },
          { content_id: @second_child.content_id },
        ],
      },
      links: {
        navigation_items: [
          @landing_page.content_id,
          @first_child.content_id,
          @second_child.content_id,
        ],
      },
    }

    assert_equal expected_content, @presenter.content
  end

  test "uses the update_type it is given" do
    presenter = PublishingApi::NavigationPresenter.new(@navigation_edition, update_type: "minor")

    assert_equal "minor", presenter.content[:update_type]
  end

  test "links only to the landing page when the navigation has no items" do
    @navigation_edition.navigation_items.destroy_all

    assert_equal [], @presenter.content[:details][:ordered_navigation_items]
    assert_equal [@landing_page.content_id], @presenter.content[:links][:navigation_items]
  end
end
