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
  let!(:nav_item_a) { create_navigation_item(position: 1) }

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

  def create_navigation_item(position:)
    child = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child.document)

    create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child.document, position:)
  end
end
