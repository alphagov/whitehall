require "test_helper"

class NavigationItemTest < ActiveSupport::TestCase
  test "belongs to navigation_edition" do
    navigation_item = NavigationItem.new

    assert_respond_to navigation_item, :navigation_edition
    assert_instance_of NavigationEdition, navigation_item.navigation_edition = NavigationEdition.new
  end

  test "belongs to child_document" do
    navigation_item = NavigationItem.new

    assert_respond_to navigation_item, :child_document
    assert_instance_of Document, navigation_item.child_document = Document.new
  end

  test "#child_edition returns the latest edition of the child document" do
    published_edition = create(:published_standard_edition)
    draft_edition = published_edition.create_draft(build_stubbed(:writer))
    navigation_item = build_stubbed(:navigation_item, child_document: published_edition.document)

    assert_equal draft_edition, navigation_item.child_edition
  end

  test "#position allows positive values" do
    navigation_item = NavigationItem.new(position: 10)

    assert_valid navigation_item
  end

  test "#position does not allow non-numeric values" do
    navigation_item = NavigationItem.new(position: "not a number")

    assert_invalid navigation_item
    assert_equal navigation_item.errors[:position].to_sentence, "is not a number"
  end

  test "#position does not allow values less than 0" do
    navigation_item = NavigationItem.new(position: -1)

    assert_invalid navigation_item
    assert_equal navigation_item.errors[:position].to_sentence, "must be greater than or equal to 0"
  end

  test "new navigation items are positioned at the bottom of the list on creation" do
    navigation_edition = create(:navigation_edition)
    nav_item_1 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document))
    nav_item_2 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document))
    nav_item_3 = NavigationItem.create!(navigation_edition: navigation_edition, child_document: FactoryBot.create(:document))

    assert_equal [1, 2, 3], navigation_edition.navigation_items.pluck(:position)
    assert_equal [nav_item_1, nav_item_2, nav_item_3], navigation_edition.navigation_items
  end

  test "updates the parent navigation edition's updated_at when a navigation item is updated" do
    navigation_edition = create(:navigation_edition)
    navigation_item = create(:navigation_item, navigation_edition:)

    Timecop.freeze(1.day.from_now) do
      assert_changes -> { navigation_edition.reload.updated_at } do
        navigation_item.update!(position: 123_456)
      end
    end
  end
end
