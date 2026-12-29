require "test_helper"

class NavigationEditionTest < ActiveSupport::TestCase
  enable_publishes_to_publishing_api

  test "belongs to navigation" do
    navigation_edition = NavigationEdition.new

    assert_respond_to navigation_edition, :navigation
    assert_instance_of Navigation, navigation_edition.navigation = Navigation.new
  end

  test "belongs to the StandardEdition that owns it" do
    edition = create(:draft_standard_edition)
    navigation_edition = create(:navigation_edition, owner: edition)

    assert_equal edition.id, navigation_edition.edition_id
    assert_equal edition, navigation_edition.reload.owner
  end

  test "delegates content_id to its navigation" do
    navigation = Navigation.new(content_id: SecureRandom.uuid)
    navigation_edition = NavigationEdition.new(navigation:)

    assert_equal navigation.content_id, navigation_edition.content_id
  end

  test "an edition can only have one navigation edition" do
    edition = create(:draft_standard_edition)
    NavigationEdition.create!(navigation: Navigation.create!(content_id: SecureRandom.uuid), owner: edition)

    assert_raises ActiveRecord::RecordNotUnique do
      NavigationEdition.create!(navigation: Navigation.create!(content_id: SecureRandom.uuid), owner: edition)
    end
  end

  test "has navigation items" do
    navigation_edition = create(:navigation_edition)
    NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document))
    NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document))

    assert_respond_to navigation_edition, :navigation_items
    assert_equal 2, navigation_edition.navigation_items.count
  end

  test "destroys its navigation items when destroyed" do
    navigation_edition = create(:navigation_edition)
    create(:navigation_item, navigation_edition:)

    assert_difference -> { NavigationItem.count }, -1 do
      navigation_edition.destroy!
    end
  end

  test "orders its navigation items by position" do
    navigation_edition = create(:navigation_edition)
    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 2)
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 1)

    assert_equal [nav_item_2, nav_item_1], navigation_edition.navigation_items
  end

  test "when a navigation item is deleted, other navigation items remain in position order" do
    navigation_edition = create(:navigation_edition)

    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 3)
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 2)
    nav_item_3 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 1)

    nav_item_2.destroy!

    assert_equal [nav_item_3, nav_item_1], navigation_edition.navigation_items
  end

  test "calls NavigationPresenter to presents itself to the Publishing API" do
    navigation_edition = create(:navigation_edition)
    fake_presenter = stub(content_id: navigation_edition.content_id, content: {})
    PublishingApi::NavigationPresenter.expects(:new).with(navigation_edition, update_type: nil).returns(fake_presenter)

    Whitehall::PublishingApi.save_draft(navigation_edition)
  end

  test "presents itself to the Publishing API when created" do
    navigation_edition = build(:navigation_edition)
    Whitehall::PublishingApi.expects(:save_draft).with(navigation_edition)

    navigation_edition.save!
  end

  test "presents itself to the Publishing API when Navigation Items are updated" do
    navigation_edition = create(:navigation_edition)
    navigation_item = create(:navigation_item, navigation_edition:)
    Whitehall::PublishingApi.expects(:save_draft).with(navigation_edition)

    navigation_item.update!(position: 123_456)
  end

  test "does not present itself when its landing page is not a draft" do
    navigation_edition = create(:navigation_edition, owner: create(:published_standard_edition))
    navigation_item = create(:navigation_item, navigation_edition:)

    Whitehall::PublishingApi.expects(:save_draft).never

    navigation_item.update!(position: 123_456)
  end

  test "presents itself when a navigation item is added" do
    navigation_edition = create(:navigation_edition)
    Whitehall::PublishingApi.expects(:save_draft).with(navigation_edition)

    create(:navigation_item, navigation_edition:)
  end

  test "presents an empty navigation when its last navigation item is removed" do
    navigation_edition = create(:navigation_edition)
    navigation_item = create(:navigation_item, navigation_edition:)

    Services.publishing_api.expects(:put_content).with(
      navigation_edition.content_id,
      has_entry(details: { ordered_navigation_items: [] }),
    )

    navigation_item.destroy!
  end

  test "presents its current navigation items, not a stale copy" do
    navigation_edition = create(:navigation_edition)
    child_document = create(:document)

    Services.publishing_api.expects(:put_content).with(
      navigation_edition.content_id,
      has_entry(details: { ordered_navigation_items: [{ content_id: child_document.content_id }] }),
    )

    NavigationItem.create!(navigation_edition:, child_document:)
  end
end
