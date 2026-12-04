# frozen_string_literal: true

require "test_helper"

class NavigationReorderTest < ActionDispatch::IntegrationTest
  extend Minitest::Spec::DSL

  setup do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
  end

  let!(:parent_edition) { create(:draft_standard_edition) }
  let!(:nav_item_a) { create_navigation_item(position: 1, title: "Child 1") }

  describe "GET navigation" do
    context "when there are fewer than two navigation items" do
      it "does not show a reorder link" do
        get navigation_admin_standard_edition_path(parent_edition)

        refute_select "a[href=?]", reorder_admin_standard_edition_navigation_path(standard_edition_id: parent_edition.id), text: "Reorder navigation items"
      end
    end

    context "when there are two or more navigation items" do
      let!(:nav_item_b) { create_navigation_item(position: 2) }

      it "shows a reorder link" do
        get navigation_admin_standard_edition_path(parent_edition)

        assert_select "a[href=?]", reorder_admin_standard_edition_navigation_path(standard_edition_id: parent_edition.id), text: "Reorder navigation items"
      end
    end
  end

  describe "GET reorder" do
    context "when there are fewer than two navigation items" do
      it "returns a 404" do
        get reorder_admin_standard_edition_navigation_path(parent_edition)

        assert_response :not_found
      end
    end

    context "when there are two or more navigation items" do
      let!(:nav_item_b) { create_navigation_item(position: 3, title: "Child 2") }
      let!(:nav_item_c) { create_navigation_item(position: 2, title: "Child 3") }

      it "displays the navigation items in order of position" do
        get reorder_admin_standard_edition_navigation_path(parent_edition)

        assert_response :success
        assert_match(/Child 1.*Child 3.*Child 2/m, ActionController::Base.helpers.strip_tags(response.body))
      end

      it "displays new nav items at the bottom of the list" do
        create_navigation_item(position: nil, title: "New nav item")

        get reorder_admin_standard_edition_navigation_path(parent_edition)

        assert_response :success
        assert_match(/Child 1.*Child 3.*Child 2.*New nav item/m, ActionController::Base.helpers.strip_tags(response.body))
      end
    end
  end

  describe "PATCH update_order" do
    let!(:nav_item_b) { create_navigation_item(position: 2, title: "Child 2") }
    let!(:nav_item_c) { create_navigation_item(position: 3, title: "Child 3") }

    it "updates the positions of the navigation items and redirects" do
      patch update_order_admin_standard_edition_navigation_path(standard_edition_id: parent_edition.id),
            params: { "ordering" => { nav_item_a.id => "3", nav_item_b.id => "1", nav_item_c.id => "2" } }

      assert_redirected_to navigation_admin_standard_edition_path(parent_edition.id)
      assert_equal "Navigation order saved successfully", flash.notice

      assert_equal 3, nav_item_a.reload.position
      assert_equal 1, nav_item_b.reload.position
      assert_equal 2, nav_item_c.reload.position

      follow_redirect!

      assert_match(/Child 2.*Child 3.*Child 1/m, ActionController::Base.helpers.strip_tags(response.body))
    end

    it "doesn't update any positions if an invalid position is provided" do
      patch update_order_admin_standard_edition_navigation_path(standard_edition_id: parent_edition.id),
            params: { "ordering" => { nav_item_a.id => "3", nav_item_b.id => "1", nav_item_c.id => "not a number" } }

      assert_redirected_to reorder_admin_standard_edition_navigation_path(parent_edition.id)
      assert_equal flash.alert, "Cannot update navigation order: Position is not a number"

      assert_equal 1, nav_item_a.reload.position
      assert_equal 2, nav_item_b.reload.position
      assert_equal 3, nav_item_c.reload.position
    end

    it "doesn't update any positions if an id for a navigation item from another navigation is provided" do
      patch update_order_admin_standard_edition_navigation_path(standard_edition_id: parent_edition.id),
            params: { "ordering" => { nav_item_a.id => "3", nav_item_b.id => "1", "999" => "2" } }

      assert_response :not_found

      assert_equal 1, nav_item_a.reload.position
      assert_equal 2, nav_item_b.reload.position
      assert_equal 3, nav_item_c.reload.position
    end
  end

  def create_navigation_item(position:, title: nil)
    child = create(:draft_standard_edition)
    if title.present?
      child.title = title
      child.save!
    end
    ParentChildRelationship.create!(parent_edition:, child_document: child.document)

    create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child.document, position:)
  end
end
