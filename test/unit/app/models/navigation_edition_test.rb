require "test_helper"

class NavigationEditionTest < ActiveSupport::TestCase
  test "belongs to navigation" do
    navigation_edition = NavigationEdition.new

    assert_respond_to navigation_edition, :navigation
    assert_instance_of Navigation, navigation_edition.navigation = Navigation.new
  end

  test "belongs to StandardEdition" do
    navigation_edition = NavigationEdition.new

    assert_respond_to navigation_edition, :edition
    assert_instance_of StandardEdition, navigation_edition.edition = StandardEdition.new
  end

  test "an edition can only have one navigation edition" do
    edition = create(:draft_standard_edition)
    NavigationEdition.create!(navigation: Navigation.create!(content_id: SecureRandom.uuid), edition:)

    assert_raises ActiveRecord::RecordNotUnique do
      NavigationEdition.create!(navigation: Navigation.create!(content_id: SecureRandom.uuid), edition:)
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

  test "puts navigation items with no position at the bottom of the list" do
    navigation_edition = create(:navigation_edition)
    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: nil)
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 2)
    nav_item_3 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 1)

    assert_equal [nav_item_3, nav_item_2, nav_item_1], navigation_edition.navigation_items
  end

  test "sorts multiple navigation items without position by created at" do
    navigation_edition = create(:navigation_edition)

    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: nil)
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 1)
    nav_item_3 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: nil)

    assert_equal [nav_item_2, nav_item_1, nav_item_3], navigation_edition.navigation_items
  end

  test "when a navigation item is deleted, other navigation items remain in position order" do
    navigation_edition = create(:navigation_edition)

    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 3)
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 2)
    nav_item_3 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document), position: 1)

    nav_item_2.destroy!

    assert_equal [nav_item_3, nav_item_1], navigation_edition.navigation_items
  end
end
