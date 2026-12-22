require "test_helper"

class Admin::StandardEditionsControllerTest < ActionController::TestCase
  extend Minitest::Spec::DSL
  include TaxonomyHelper

  should_be_an_admin_controller

  setup do
    @organisation = create(:organisation)
    login_as :writer, @organisation
  end

  test "GET new with a type parameter renders correct template" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    get :new, params: { configurable_document_type: "test_type" }

    assert_response :ok
    assert_template "admin/editions/new"
  end

  view_test "GET new with a `parent_edition_id` populates a hidden input in the form" do
    parent_edition = create(:standard_edition)
    get :new, params: { configurable_document_type: "test_type", parent_edition_id: parent_edition.id }
    assert_response :ok
    assert_select "input[type='hidden'][name='edition[parent_edition_id]'][value='#{parent_edition.id}']"
  end

  view_test "GET features shows the Child Of Banner for a child edition" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } }))
    parent_edition = create(:draft_standard_edition, title: "Parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :features, params: { id: child_edition.id, locale: :en }

    assert_select ".app-c-child-of-banner__title", text: /Parent edition/
  end

  view_test "GET features shows the Child Of Banner which links to the latest parent edition" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } }))
    parent_edition = create(:draft_standard_edition, title: "Original parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    new_parent_edition = parent_edition.create_draft(create(:user))
    new_parent_edition.update!(title: "New parent edition", change_note: "New parent edition change note")

    get :features, params: { id: child_edition.id, locale: :en }

    assert_select ".app-c-child-of-banner__title", text: /New parent edition/
    assert_select ".app-c-child-of-banner__link[href='#{child_pages_admin_standard_edition_path(new_parent_edition)}']"
  end

  view_test "GET new with a `parent_edition_id` shows the Child Of Banner for the parent edition" do
    parent_edition = create(:standard_edition, title: "Parent edition")
    get :new, params: { configurable_document_type: "test_type", parent_edition_id: parent_edition.id }
    assert_select ".app-c-child-of-banner__title", text: /Parent edition/
  end

  view_test "GET choose_type with a `parent_edition_id` shows the Child Of Banner for the parent edition" do
    parent_edition = create(:standard_edition, title: "Parent edition")
    get :choose_type, params: { group: "all", parent_edition_id: parent_edition.id }
    assert_select ".app-c-child-of-banner__title", text: /Parent edition/
  end

  view_test "GET choose_type without a `parent_edition_id` does not show the Child Of Banner" do
    get :choose_type, params: { group: "all" }
    assert_select ".app-c-child-of-banner", count: 0
  end

  view_test "GET choose_type with a `parent_edition_id` for an edition the user cannot see does not show the Child Of Banner" do
    parent_edition = create(:standard_edition, :access_limited_by_organisations, title: "Parent edition")
    get :choose_type, params: { group: "all", parent_edition_id: parent_edition.id }
    assert_select ".app-c-child-of-banner", count: 0
  end

  view_test "POST create with a `parent_edition_id` shows the Child Of Banner when the form is invalid" do
    parent_edition = create(:standard_edition, title: "Parent edition")
    post :create, params: { edition: { configurable_document_type: "test_type", title: "", block_content: { "field_attribute" => "" } }, parent_edition_id: parent_edition.id }
    assert_template "admin/editions/new"
    assert_select ".app-c-child-of-banner__title", text: /Parent edition/
  end

  view_test "GET show for a child edition shows its parent with links to view and edit it" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type").merge(build_configurable_document_type("parent_landing_page", { "title" => "Parent" })),
    )
    parent_edition = create(:draft_standard_edition, configurable_document_type: "parent_landing_page", title: "Parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__parent-edition" do
      assert_select "h2", text: "Parent landing page"
      assert_select "td", text: "Parent edition"
      assert_select "a[href='#{admin_standard_edition_path(parent_edition)}']", text: /View/
      assert_select "a[href='#{edit_admin_standard_edition_path(parent_edition)}']", text: /Edit/
    end
  end

  view_test "GET show for a child edition shows its most recent parent with links to view and edit it" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type").merge(build_configurable_document_type("parent_landing_page", { "title" => "Parent" })),
    )
    parent_edition = create(:draft_standard_edition, configurable_document_type: "parent_landing_page", title: "Original parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    new_parent_edition = parent_edition.create_draft(create(:user))
    new_parent_edition.update!(title: "New parent edition", change_note: "New parent edition change note")

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__parent-edition" do
      assert_select "h2", text: "Parent landing page"
      assert_select "td", text: "New parent edition"
      assert_select "a[href='#{admin_standard_edition_path(new_parent_edition)}']", text: /View/
      assert_select "a[href='#{edit_admin_standard_edition_path(new_parent_edition)}']", text: /Edit/
      assert_select ".govuk-tag", text: /Draft/i
    end
  end

  view_test "GET show for a child edition does not link to edit a parent that is not editable" do
    parent_edition = create(:published_standard_edition, title: "Parent edition")
    child_edition = create(:draft_standard_edition)
    parent_relationship = ParentChildRelationship.new(parent_edition:, child_document: child_edition.document)
    parent_relationship.save!(validate: false)

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__parent-edition a", text: /View/
    assert_select ".app-view-summary__parent-edition a", text: /Edit/, count: 0
  end

  view_test "GET show for a child edition does not show a parent the user cannot see" do
    parent_edition = create(:draft_standard_edition, :access_limited_by_organisations, title: "Parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__parent-edition", count: 0
  end

  view_test "GET show for an edition without a parent does not show a parent section" do
    edition = create(:draft_standard_edition)

    get :show, params: { id: edition.id }

    assert_select ".app-view-summary__parent-edition", count: 0
  end

  view_test "GET show for a child edition without other child pages shows an empty other child pages section" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__other-child-documents" do
      assert_select "h2", text: "Other child pages"
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages"
      assert_select "p", text: "No other child pages for this document"
    end
  end

  view_test "GET show for a child edition shows the Child Of Banner which links to the latest parent edition" do
    parent_edition = create(:draft_standard_edition, title: "Original parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    new_parent_edition = parent_edition.create_draft(create(:user))
    new_parent_edition.update!(title: "New parent edition", change_note: "New parent edition change note")

    get :show, params: { id: child_edition.id }

    assert_select ".app-c-child-of-banner__title", text: /New parent edition/
    assert_select ".app-c-child-of-banner__link[href='#{child_pages_admin_standard_edition_path(new_parent_edition)}']"
  end

  view_test "GET show for a child edition lists the other child pages of its parent" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "This child")
    other_child_edition = create(:draft_standard_edition, title: "Other child")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    ParentChildRelationship.create!(parent_edition:, child_document: other_child_edition.document)

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__other-child-documents" do
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages"
      assert_select "td", text: "Other child"
      assert_select "td", text: /ago\s*by #{other_child_edition.last_author.name}/
      assert_select ".govuk-tag", text: /draft/i
      assert_select "a[href='#{admin_standard_edition_path(other_child_edition)}']", text: /View/
      assert_select "td", text: "This child", count: 0
    end
  end

  view_test "GET show for a parent edition without child pages shows an empty child pages section" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents" do
      assert_select "h2", text: "Child pages"
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Add child pages"
      assert_select "p", text: "No child pages for this document"
    end
  end

  view_test "GET show for a published parent edition without child pages does not show \"Add child pages\" link" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )

    parent_edition = create(:published_standard_edition, configurable_document_type: "test_type")

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents" do
      assert_select "h2", text: "Child pages"
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Add child pages", count: 0
      assert_select "p", text: "No child pages for this document"
    end
  end

  view_test "GET child_pages for a published parent edition without child pages does not show \"Add Child Pages\" button in read only preview" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )

    parent_edition = create(:published_standard_edition, configurable_document_type: "test_type")

    get :child_pages, params: { id: parent_edition.id }

    assert_select "a[href='#{admin_new_document_path(parent_edition_id: parent_edition.id)}']", text: /Add new child page/, count: 0
  end

  view_test "GET show for a parent edition with child pages lists them with links to view them and edit the child pages" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child edition")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents" do
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages"
      assert_select "td", text: "Child edition"
      assert_select "td", text: /ago\s*by #{child_edition.last_author.name}/
      assert_select ".govuk-tag", text: /draft/i
      assert_select "a[href='#{admin_standard_edition_path(child_edition)}']", text: /View/
    end
  end

  view_test "GET show for a published parent edition with child pages does not show the \"Edit child pages\" link" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child edition")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents" do
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages", count: 0
      assert_select "td", text: "Child edition"
    end
  end

  view_test "GET show for a scheduled parent edition with child pages shows the \"Edit child pages\" link" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:scheduled_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child edition")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents" do
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages"
    end
  end

  view_test "GET show for a child edition of a published parent does not show the \"Edit child pages\" link" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "This child")
    other_child_edition = create(:draft_standard_edition, title: "Other child")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    ParentChildRelationship.create!(parent_edition:, child_document: other_child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    get :show, params: { id: child_edition.id }

    assert_select ".app-view-summary__other-child-documents" do
      assert_select "a[href='#{child_pages_admin_standard_edition_path(parent_edition)}']", text: "Edit child pages", count: 0
      assert_select "td", text: "Other child"
    end
  end

  view_test "GET show for a parent edition with child pages lists them in order of date created" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    child_edition_1 = create(:draft_standard_edition, title: "Child edition 1")
    child_edition_2 = create(:draft_standard_edition, title: "Child edition 2")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition_1.document)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition_2.document)

    get :show, params: { id: parent_edition.id }

    rendered_text = ActionController::Base.helpers.strip_tags(response.body)

    assert_match(/View Child edition 1.*View Child edition 2/m, rendered_text)
  end

  view_test "GET child-pages for a parent edition with child pages shows the child pages table" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )

    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child edition 1")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    get :child_pages, params: { id: parent_edition.id }

    assert_select "td", text: "Child edition 1"
  end

  view_test "GET show for a parent edition does not show child pages the user cannot see" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
    )
    parent_edition = create(:draft_standard_edition)
    hidden_child = create(:draft_standard_edition, :access_limited_by_organisations, title: "Hidden child")
    ParentChildRelationship.create!(parent_edition:, child_document: hidden_child.document)

    get :show, params: { id: parent_edition.id }

    assert_select ".app-view-summary__child-documents p", text: "No child pages for this document"
  end

  view_test "GET show for an edition whose type does not allow child pages does not show a child pages section" do
    edition = create(:draft_standard_edition)

    get :show, params: { id: edition.id }

    assert_select ".app-view-summary__child-documents", count: 0
  end

  view_test "visiting a 'new edition' page when no Organisation set on the current user" do
    login_as create(:user, organisation: nil)

    configurable_document_type = build_configurable_document_type(
      "test_type",
      {
        "forms" => {
          "documents" => {
            "fields" => {
              "lead_organisations" => {
                "title" => "Lead organisations",
                "required" => true,
                "block" => "ordered_select_with_search_tagging",
                "container" => "organisations",
                "attribute_path" => %w[lead_organisation_ids],
                "size" => 4,
                "translatable" => false,
              },
            },
          },
        },
      },
    )
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    get :new, params: { configurable_document_type: "test_type" }

    assert_response :success
  end

  view_test "GET new pre-selects the user's organisation in the lead organisations field, if lead organisations are required" do
    configurable_document_type = build_configurable_document_type(
      "test_type",
      {
        "forms" => {
          "documents" => {
            "fields" => {
              "lead_organisations" => {
                "title" => "Lead organisations",
                "required" => true,
                "block" => "ordered_select_with_search_tagging",
                "container" => "organisations",
                "attribute_path" => %w[lead_organisation_ids],
                "size" => 4,
                "translatable" => false,
              },
            },
          },
        },
      },
    )
    ConfigurableDocumentType.setup_test_types(configurable_document_type)
    organisation = create(:organisation)
    login_as create(:gds_admin, organisation:)

    get :new, params: { configurable_document_type: "test_type" }

    assert assigns(:edition).lead_organisation_association_required?
    assert_select "select[name='edition[lead_organisation_ids][]']" do
      assert_select "option[selected='selected']", text: organisation.name
    end
  end

  view_test "GET new does not pre-select the user's organisation in the lead organisations field, if organisation are only enabled" do
    configurable_document_type = build_configurable_document_type(
      "test_type",
      {
        "forms" => {
          "documents" => {
            "fields" => {
              "lead_organisations" => {
                "title" => "Lead organisations",
                "required" => false,
                "block" => "ordered_select_with_search_tagging",
                "container" => "organisations",
                "attribute_path" => %w[lead_organisation_ids],
                "size" => 4,
                "translatable" => false,
              },
            },
          },
        },
      },
    )
    ConfigurableDocumentType.setup_test_types(configurable_document_type)
    organisation = create(:organisation)
    login_as create(:gds_admin, organisation:)

    get :new, params: { configurable_document_type: "test_type" }

    assert assigns(:edition).organisation_association_enabled?
    assert_not assigns(:edition).lead_organisation_association_required?
    assert_select "select[name='edition[lead_organisation_ids][]']" do
      refute_select "option[selected='selected']"
    end
  end

  test "GET new returns a not_found response when no configurable_document_type parameter is provided" do
    get :new
    assert_response :not_found
    assert_template "admin/errors/not_found"
  end

  view_test "GET choose_type scopes the list of types to types that the user has permission to use" do
    configurable_document_type_user_org = build_configurable_document_type("test_type", { "title" => "Test Type One", "settings" => { "organisations" => [@current_user.organisation.content_id] } })
    configurable_document_type_other_org = build_configurable_document_type("other_type", { "title" => "Test Type Two", "settings" => { "organisations" => [SecureRandom.uuid] } })

    ConfigurableDocumentType.setup_test_types(configurable_document_type_user_org
                                                .merge(configurable_document_type_other_org))
    get :choose_type
    assert_response :ok
    assert_dom "label", "Test Type One"
    refute_dom "label", "Test Type Two"
  end

  view_test "GET choose_type displays all types if the group is 'all'" do
    type_one = build_configurable_document_type("type_one", { "title" => "Type One", "settings" => { "configurable_document_group" => "one" } })
    type_two = build_configurable_document_type("type_two", { "title" => "Type Two", "settings" => { "configurable_document_group" => "two" } })
    ConfigurableDocumentType.setup_test_types({}.merge(type_one, type_two))
    get :choose_type, params: { group: "all" }
    assert_response :ok
    assert_dom "h1", "New standard document"
    assert_dom "label", "Type One"
    assert_dom "label", "Type Two"
  end

  view_test "GET choose_type displays types from group" do
    type_one = build_configurable_document_type("type_one", { "title" => "Type One", "settings" => { "configurable_document_group" => "group_one" } })
    type_two = build_configurable_document_type("type_two", { "title" => "Type Two", "settings" => { "configurable_document_group" => "group_two" } })
    ConfigurableDocumentType.setup_test_types({}.merge(type_one, type_two))
    get :choose_type, params: { group: "group_two" }
    assert_response :ok
    assert_dom "h1", "New group two"
    refute_dom "label", "Type One"
    assert_dom "label", "Type Two"
  end

  view_test "GET choose_type returns a not found response when an invalid group parameter is provided" do
    get :choose_type, params: { group: "non_existent_type" }
    assert_response :not_found
    assert_template "admin/errors/not_found"
  end

  view_test "GET choose_type with a `parent_edition_id` populates a hidden input in the form" do
    type_one = build_configurable_document_type("type_one", { "title" => "Type One", "settings" => { "configurable_document_group" => "group_one" } })
    ConfigurableDocumentType.setup_test_types({}.merge(type_one))
    get :choose_type, params: { group: "group_one", parent_edition_id: 123 }
    assert_response :ok
    assert_select "input[type=hidden][name=parent_edition_id][value=123]"
  end

  view_test "GET change_type shows only permitted sibling types in the same group as the current edition's type" do
    current_type = build_configurable_document_type("current_type", { "title" => "Current Type", "settings" => { "configurable_document_group" => "group_type" } })
    permitted_sibling_type = build_configurable_document_type("permitted_sibling_type", { "title" => "Permitted Sibling Type", "settings" => { "configurable_document_group" => "group_type", "organisations" => [@current_user.organisation.content_id] } })
    non_permitted_sibling_type = build_configurable_document_type("non_permitted_sibling_type", { "title" => "Non-permitted Sibling Type", "settings" => { "configurable_document_group" => "group_type", "organisations" => [SecureRandom.uuid] } })
    permitted_non_sibling_type = build_configurable_document_type("permitted_non_sibling_type", { "title" => "Permitted Non-sibling Type", "settings" => { "organisations" => [@current_user.organisation.content_id] } })
    ConfigurableDocumentType.setup_test_types(
      current_type.merge(permitted_sibling_type)
        .merge(non_permitted_sibling_type)
        .merge(permitted_non_sibling_type),
    )
    edition = create(:standard_edition, configurable_document_type: "current_type")
    get :change_type, params: { id: edition.id }
    assert_response :ok
    assert_dom "label", permitted_sibling_type["permitted_sibling_type"]["title"]
    refute_dom "label", current_type["current_type"]["title"]
    refute_dom "label", non_permitted_sibling_type["non_permitted_sibling_type"]["title"]
    refute_dom "label", permitted_non_sibling_type["permitted_non_sibling_type"]["title"]
  end

  view_test "GET change_type shows error message if the edition is not in a convertable state" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)
    edition = create(:published_standard_edition, configurable_document_type: "test_type")
    get :change_type, params: { id: edition.id }
    assert_response :ok
    assert_dom "h1", "Cannot change document type"
    assert_dom "p", "You can only change the document type of draft, submitted or rejected editions."
  end

  view_test "GET change_type shows error message if the current document type cannot be changed" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)
    edition = create(:standard_edition, :draft, configurable_document_type: "test_type")

    @controller.instance_variable_set(:@available_types, [])

    get :change_type, params: { id: edition.id }
    assert_response :ok
    assert_dom "h1", "Cannot change document type"
    assert_dom "p", "It is not possible to change the type of this document."
  end

  view_test "GET change_type_preview shows the document type change preview" do
    old_type = build_configurable_document_type("old_type", { "title" => "Old Type" })
    new_type = build_configurable_document_type("new_type", { "title" => "New Type", "settings" => { "configurable_document_group" => "group_type" } })
    ConfigurableDocumentType.setup_test_types(old_type.merge(new_type))
    edition = create(:standard_edition, configurable_document_type: "old_type")
    get :change_type_preview, params: { id: edition.id, configurable_document_type: "new_type" }
    assert_response :ok
    assert_dom "h1", "Review document type change"
  end

  view_test "PATCH apply_change_type succeeds if user has permission and params are valid" do
    original_document_type = build_configurable_document_type("original_document_type")
    new_document_type = build_configurable_document_type("new_document_type")
    ConfigurableDocumentType.setup_test_types(original_document_type.merge(new_document_type))
    edition = create(:draft_standard_edition, configurable_document_type: "original_document_type")
    StandardEdition.any_instance.stubs(:update_configurable_document_type).returns(true)

    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_document_type" }
    assert_redirected_to admin_standard_edition_path(edition)
    assert_equal "Document type changed successfully.", flash[:notice]
  end

  view_test "PATCH apply_change_type fails if params aren't valid" do
    original_document_type = build_configurable_document_type("original_document_type")
    new_document_type = build_configurable_document_type("new_document_type")
    ConfigurableDocumentType.setup_test_types(original_document_type.merge(new_document_type))
    edition = create(:published_standard_edition, configurable_document_type: "original_document_type")
    edition.stubs(:update_configurable_document_type).returns(false)
    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_document_type" }
    assert_redirected_to change_type_preview_admin_standard_edition_path(edition, configurable_document_type: "new_document_type")
    assert_equal "Could not change document type.", flash[:alert]
  end

  test "GET change_type is forbidden for an edition access-limited to another organisation" do
    setup_convertible_test_types
    edition = create(:draft_standard_edition, :access_limited_by_organisations, configurable_document_type: "original_type")

    get :change_type, params: { id: edition.id }

    assert_response :forbidden
  end

  test "GET change_type_preview is forbidden for an edition access-limited to another organisation" do
    setup_convertible_test_types
    edition = create(:draft_standard_edition, :access_limited_by_organisations, configurable_document_type: "original_type")

    get :change_type_preview, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_response :forbidden
  end

  test "PATCH apply_change_type is forbidden for an edition access-limited to another organisation and does not change the type" do
    setup_convertible_test_types
    edition = create(:draft_standard_edition, :access_limited_by_organisations, configurable_document_type: "original_type")

    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_response :forbidden
    assert_equal "original_type", edition.reload.configurable_document_type
  end

  test "GET change_type redirects a writer with the historic content message for a historic edition" do
    setup_convertible_test_types
    edition = historic_draft_standard_edition

    get :change_type, params: { id: edition.id }

    assert_redirected_to admin_standard_edition_path(edition)
    assert_match(/history mode/, flash[:alert])
  end

  test "GET change_type_preview redirects a writer with the historic content message for a historic edition" do
    setup_convertible_test_types
    edition = historic_draft_standard_edition

    get :change_type_preview, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_redirected_to admin_standard_edition_path(edition)
    assert_match(/history mode/, flash[:alert])
  end

  test "PATCH apply_change_type redirects a writer with the historic content message for a historic edition and does not change the type" do
    setup_convertible_test_types
    edition = historic_draft_standard_edition

    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_redirected_to admin_standard_edition_path(edition)
    assert_match(/history mode/, flash[:alert])
    assert_equal "original_type", edition.reload.configurable_document_type
  end

  test "PATCH apply_change_type is allowed for a GDS editor on a historic edition" do
    setup_convertible_test_types
    edition = historic_draft_standard_edition
    login_as :gds_editor, @organisation
    StandardEdition.any_instance.stubs(:update_configurable_document_type).returns(true)

    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_redirected_to admin_standard_edition_path(edition)
    assert_equal "Document type changed successfully.", flash[:notice]
  end

  test "GET change_type_preview is forbidden for a target type the user cannot create" do
    setup_convertible_test_types(new_type_organisations: [SecureRandom.uuid])
    edition = create(:draft_standard_edition, configurable_document_type: "original_type")

    get :change_type_preview, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_response :forbidden
  end

  test "PATCH apply_change_type is forbidden for a target type the user cannot create and does not change the type" do
    setup_convertible_test_types(new_type_organisations: [SecureRandom.uuid])
    edition = create(:draft_standard_edition, configurable_document_type: "original_type")

    patch :apply_change_type, params: { id: edition.id, configurable_document_type: "new_type" }

    assert_response :forbidden
    assert_equal "original_type", edition.reload.configurable_document_type
  end

  test "POST create for an organisation-restricted type is forbidden for a user outside the permitted organisations and creates nothing" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("restricted_type", { "settings" => { "organisations" => [SecureRandom.uuid] } }),
    )

    assert_no_difference -> { StandardEdition.count } do
      post :create, params: { edition: { configurable_document_type: "restricted_type", title: "Title", summary: "Summary", block_content: { "field_attribute" => "Body" }, previously_published: false } }
    end

    assert_response :forbidden
  end

  test "POST create for an organisation-restricted type is allowed for a user in a permitted organisation" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("restricted_type", { "settings" => { "organisations" => [@organisation.content_id] } }),
    )

    assert_difference -> { StandardEdition.count }, 1 do
      post :create, params: { edition: { configurable_document_type: "restricted_type", title: "Title", summary: "Summary", block_content: { "field_attribute" => "Body" }, previously_published: false } }
    end

    assert_response :redirect
  end

  %i[writer gds_admin].each do |role|
    view_test "POST create by a #{role} access-limiting a new edition to another organisation shows a validation error rather than a permission error" do
      ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))
      login_as role, @organisation
      other_organisation = create(:organisation)

      assert_no_difference -> { StandardEdition.count } do
        post :create, params: {
          edition: {
            configurable_document_type: "test_type",
            title: "Title",
            summary: "Summary",
            block_content: { "field_attribute" => "Body" },
            previously_published: false,
            access_limiting: "organisations",
            access_limiting_organisation_ids: [other_organisation.id],
          },
        }
      end

      assert_response :ok
      assert_template "admin/editions/new"
      assert_select ".govuk-error-summary a", text: "Access limiting organisations must include your own organisation"
    end
  end

  view_test "GET edit renders default fields for a standard document" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = build(:standard_edition, :with_organisations)
    edition.save!

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "label", text: "Title (required)"
    assert_select "label", text: "Summary (required)"
    assert_select "legend", text: "Schedule publication"
    assert_select "legend", text: "Review date"
    assert_select "legend", text: "Limit access"
  end

  view_test "GET edit for a child edition shows the Child Of Banner which links to the latest parent edition" do
    parent_edition = create(:draft_standard_edition, title: "Original parent edition")
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    new_parent_edition = parent_edition.create_draft(create(:user))
    new_parent_edition.update!(title: "New parent edition", change_note: "New parent edition change note")

    get :edit, params: { id: child_edition.id }

    assert_select ".app-c-child-of-banner__title", text: /New parent edition/
    assert_select ".app-c-child-of-banner__link[href='#{child_pages_admin_standard_edition_path(new_parent_edition)}']"
  end

  view_test "GET edit renders access limiting fields when organisations are enabled" do
    configurable_document_type = build_configurable_document_type(
      "test_type",
      {
        "forms" => {
          "documents" => {
            "fields" => {
              "lead_organisations" => {
                "title" => "Lead organisations",
                "required" => false,
                "block" => "ordered_select_with_search_tagging",
                "container" => "organisations",
                "attribute_path" => %w[lead_organisation_ids],
                "size" => 4,
                "translatable" => false,
              },
            },
          },
        },
      },
    )
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = build(:standard_edition, :with_organisations)
    edition.save!

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "legend", text: "Limit access"
  end

  view_test "GET edit shows the current GOV.UK URL as a link when the edition has a live edition" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    edition = create(:draft_standard_edition, configurable_document_type: "test_type", document: published_edition.document)

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select ".app-view-edit-edition__page-address" do
      assert_select "h3", "URL"
      assert_select "p", text: /Current GOV\.UK URL:/
      assert_select "a.govuk-link[href=?]", published_edition.public_url, text: published_edition.public_url
    end
  end

  view_test "GET new does not show the URL controls" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    get :new, params: { configurable_document_type: "test_type" }

    assert_response :ok
    refute_select "label", text: /Keep current URL/
  end

  view_test "GET edit does not show the URL controls for a draft with no live edition" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, configurable_document_type: "test_type")

    get :edit, params: { id: edition }

    assert_response :ok
    refute_select "label", text: /Keep current URL/
  end

  view_test "GET edit pre-selects the 'Keep current URL' option when slug_override is set" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type", title: "Original title")
    edition = published_edition.create_draft(published_edition.authors.first)
    edition.title = "Renamed title"
    edition.slug_override = published_edition.slug
    edition.save!(validate: false)

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=radio][name=?]", "edition[slug_override]", count: 2
    assert_select "input[type=radio][name=?][value=?][checked]", "edition[slug_override]", published_edition.slug
    refute_select "input[type=radio][name=?][value=''][checked]", "edition[slug_override]"
  end

  view_test "GET edit pre-selects the 'Keep current URL' option when slug_override is nil and the draft slug matches the live slug" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type", title: "Shared title")
    edition = published_edition.create_draft(published_edition.authors.first)

    assert_nil edition.slug_override
    assert_equal published_edition.slug, edition.slug

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=radio][name=?]", "edition[slug_override]", count: 2
    assert_select "input[type=radio][name=?][value=?][checked]", "edition[slug_override]", published_edition.slug
    refute_select "input[type=radio][name=?][value=''][checked]", "edition[slug_override]"
  end

  view_test "GET edit pre-selects the 'Keep current URL' option when slug_override is blank and the draft slug matches the live slug" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type", title: "Shared title")
    edition = published_edition.create_draft(published_edition.authors.first)
    edition.slug_override = ""
    edition.save!(validate: false)

    assert_equal "", edition.slug_override
    assert_equal published_edition.slug, edition.slug

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=radio][name=?]", "edition[slug_override]", count: 2
    assert_select "input[type=radio][name=?][value=?][checked]", "edition[slug_override]", published_edition.slug
    refute_select "input[type=radio][name=?][value=''][checked]", "edition[slug_override]"
  end

  view_test "GET edit pre-selects the 'Update URL to match title' option when slug_override is nil and the draft slug differs from the live slug" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    edition = published_edition.create_draft(published_edition.authors.first)
    edition.title = "Different title"
    edition.slug_override = nil
    edition.save!(validate: false)

    assert_nil edition.slug_override
    assert_not_equal published_edition.slug, edition.slug

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=radio][name=?]", "edition[slug_override]", count: 2
    assert_select "input[type=radio][name=?][value=''][checked]", "edition[slug_override]"
    refute_select "input[type=radio][name=?][value=?][checked]", "edition[slug_override]", published_edition.slug
  end

  view_test "GET edit pre-selects the 'Update URL to match title' option when slug_override is blank and the draft slug differs from the live slug" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    edition = published_edition.create_draft(published_edition.authors.first)
    edition.title = "Different title"
    edition.slug_override = ""
    edition.save!(validate: false)

    assert_equal "", edition.slug_override
    assert_not_equal published_edition.slug, edition.slug

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=radio][name=?]", "edition[slug_override]", count: 2
    assert_select "input[type=radio][name=?][value=''][checked]", "edition[slug_override]"
    refute_select "input[type=radio][name=?][value=?][checked]", "edition[slug_override]", published_edition.slug
  end

  view_test "GET edit shows the URL change explanation and option labels" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    edition = published_edition.create_draft(published_edition.authors.first)

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "p", text: "The title has changed since this URL was created. Choose whether to keep the current URL or update it to match the title."
    assert_select "label", text: "Keep current URL"
    assert_select "label", text: "Update URL to match title"
  end

  view_test "GET edit warns that child page URLs will also be updated when the edition allows child pages" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    edition = published_edition.create_draft(published_edition.authors.first)
    create(:standard_edition, configurable_document_type: "test_type", parent_edition_id: edition.id)

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "label", text: "Update URL to match title – this will update child page URLs too"
  end

  view_test "GET edit renders only the fields for the selected tab" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "label" => "Document",
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type")

    get :edit, params: { id: edition, current_tab: "extra_fields" }

    assert_response :ok
    assert_select "label", text: "Sidebar"
    refute_select "label", text: "Body"
  end

  view_test "GET edit renders change notes on the documents tab" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "label" => "Document",
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "test_type")
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type", document: published_edition.document)

    assert edition.change_note_required?, "Expected change_note_required? to be true for this test"

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "legend", text: "Do users have to know the content has changed?"
  end

  view_test "GET edit does not render change notes on a dynamic tab" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "label" => "Document",
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    published_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "test_type")
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type", document: published_edition.document)

    assert edition.change_note_required?, "Expected change_note_required? to be true for this test"

    get :edit, params: { id: edition, current_tab: "extra_fields" }

    assert_response :ok
    refute_select "legend", text: "Do users have to know the content has changed?"
  end

  view_test "GET edit renders 'Save and go to document summary' button and Cancel link on the document tab" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type")

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "button", text: "Save"
    assert_select "button", text: "Save and go to document summary"
    assert_select "a", text: "Cancel"
    assert_select "#govspeak_tab"
    assert_select "#history_tab"
  end

  view_test "GET edit does not render 'Save and go to document summary' button on a dynamic tab" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type")

    get :edit, params: { id: edition, current_tab: "extra_fields" }

    assert_response :ok
    assert_select "button", text: "Save"
    refute_select "button", text: "Save and go to document summary"
    refute_select "a", text: "Cancel"
    refute_select "#govspeak_tab"
    refute_select "#history_tab"
  end

  view_test "GET edit renders previously published form controls if backdating is enabled" do
    configurable_document_type = build_configurable_document_type("test_type", { "settings" => { "backdating_enabled" => true } })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = build(:standard_edition, :with_organisations)
    edition.save!

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "legend", text: "First published date"
  end

  view_test "GET edit renders the history mode form controls when history mode is enabled" do
    configurable_document_type = build_configurable_document_type("test_type", { "settings" => { "history_mode_enabled" => true } })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = build(:published_standard_edition, :with_organisations)
    edition.save!

    draft = edition.create_draft(edition.authors.first)
    login_as :managing_editor
    get :edit, params: { id: draft.id }

    assert_response :ok
    assert_select "legend", text: "Political"
  end

  view_test "GET edit renders Attachments tab and alternative format provider select when file attachments are enabled" do
    configurable_document_type = build_configurable_document_type("test_type", { "settings" => { "file_attachments_enabled" => true } })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations)

    login_as :managing_editor
    get :edit, params: { id: edition.id }

    assert_response :ok
    assert_select "a[href=\"#{admin_edition_attachments_path(edition)}\"]", text: "Attachments"
    assert_select "#edition_alternative_format_provider_id"
  end

  view_test "GET edit does not render the Attachments tab when file attachments are disabled" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations)

    login_as :managing_editor
    get :edit, params: { id: edition.id }

    assert_response :ok
    assert_select "a[href=\"#{admin_edition_attachments_path(edition)}\"]", false
  end

  view_test "GET features renders the currently featured tab with featured editions" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    featured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 1", configurable_document_type: "test_type", topical_event_documents: [edition.document])
    unfeatured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 2", configurable_document_type: "test_type",
                                                                                  topical_event_documents: [edition.document])
    feature_list = edition.feature_lists.create!(locale: edition.primary_locale)
    create(:feature, feature_list:, document: featured_edition.document)

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }

    assert_response :ok
    assert_select "#currently_featured_tab p", text: featured_edition.title
    refute_dom "#currently_featured_tab p", text: unfeatured_edition.title
  end

  view_test "GET features renders the currently featured tab with editions that have a translation for the selected locale" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      :translated,
      primary_locale: :en,
      translated_into: %w[cy fr],
      configurable_document_type: "topical_event",
    )

    featured_edition = create(:published_standard_edition,
                              :with_organisations,
                              :translated,
                              primary_locale: :en,
                              translated_into: %w[cy],
                              configurable_document_type: "test_type",
                              topical_event_documents: [featuring_edition.document])

    feature_list = featuring_edition.feature_lists.create!(locale: :cy)
    create(:feature, feature_list:, document: featured_edition.document)

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :cy }

    assert_response :ok
    assert_select "#currently_featured_tab p", text: with_locale(:cy) { featured_edition.title }

    get :features, params: { id: featuring_edition.id, locale: :fr }
    assert_response :ok
    refute_dom "#currently_featured_tab p", text: with_locale(:fr) { featured_edition.title }

    get :features, params: { id: featuring_edition.id, locale: :de }
    assert_response :not_found
  end

  view_test "GET features renders the documents search tab with all editions, not just those tagged" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    tagged_editions = create_list(:published_standard_edition, 2, :with_organisations, configurable_document_type: "test_type",
                                                                                       topical_event_documents: [edition.document])
    untagged_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "test_type")

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }

    assert_response :ok
    tagged_editions.each do |edition|
      assert_select "#documents_tab p", text: edition.title
    end
    assert_dom "#documents_tab p", text: untagged_edition.title # even the untagged edition appears because tagging is no longer a requirement
  end

  view_test "GET features renders the documents search tab without editions already featured" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    featured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 1", configurable_document_type: "test_type", topical_event_documents: [edition.document])
    unfeatured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 2", configurable_document_type: "test_type",
                                                                                  topical_event_documents: [edition.document])
    feature_list = edition.feature_lists.create!(locale: edition.primary_locale)
    create(:feature, feature_list:, document: featured_edition.document)

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }

    assert_response :ok
    assert_select "#documents_tab p", text: unfeatured_edition.title
    refute_dom "#documents_tab p", text: featured_edition.title
  end

  view_test "GET features renders the documents search tab with editions that have a translation for the selected locale" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      :translated,
      primary_locale: :en,
      translated_into: %w[cy fr],
      configurable_document_type: "topical_event",
    )

    tagged_edition = create(:published_standard_edition,
                            :with_organisations,
                            :translated,
                            primary_locale: :en,
                            translated_into: %w[cy],
                            configurable_document_type: "test_type",
                            topical_event_documents: [featuring_edition.document])

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :cy }

    assert_response :ok
    assert_select "#documents_tab p", text: with_locale(:cy) { tagged_edition.title }

    get :features, params: { id: featuring_edition.id, locale: :fr }
    assert_response :ok
    refute_dom "#documents_tab p", text: with_locale(:fr) { tagged_edition.title }
  end

  view_test "GET features renders the documents search tab with only published editions tagged to the featuring edition" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    published_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "test_type", topical_event_documents: [featuring_edition.document])
    draft_edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type", topical_event_documents: [featuring_edition.document])
    unpublished_edition = create(:unpublished_standard_edition, :with_organisations, configurable_document_type: "test_type", topical_event_documents: [featuring_edition.document])

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en }

    assert_response :ok
    assert_select "#documents_tab p", text: published_edition.title
    refute_dom "#documents_tab p", text: draft_edition.title
    refute_dom "#documents_tab p", text: unpublished_edition.title
  end

  view_test "GET features filters documents by title" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    edition_to_display = create(
      :published_standard_edition,
      :with_organisations,
      title: "Test document to match",
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
    )

    another_edition = create(
      :published_standard_edition,
      :with_organisations,
      title: "Totally different title",
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
    )

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, title: "Test document" }

    assert_response :ok
    assert_select "#documents_tab p", text: edition_to_display.title
    refute_dom "#documents_tab p", text: another_edition.title
  end

  view_test "GET features filters documents by author" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )
    author = create(:user, name: "Test author")
    edition_to_display = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
      authors: [author],
    )
    another_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
    )

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, author: author.id }

    assert_response :ok
    assert_select "#documents_tab p", text: edition_to_display.title
    refute_dom "#documents_tab p", text: another_edition.title
  end

  view_test "GET features filters documents by organisation" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )
    organisation_1 = create(:organisation, name: "Test organisation 1")
    organisation_2 = create(:organisation, name: "Test organisation 2")

    edition_to_display = create(
      :published_standard_edition,
      organisations: [organisation_1],
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
    )
    another_edition = create(
      :published_standard_edition,
      organisations: [organisation_2],
      configurable_document_type: "test_type",
      topical_event_documents: [featuring_edition.document],
    )

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, organisation: organisation_1.id }

    assert_response :ok
    assert_select "#documents_tab p", text: edition_to_display.title
    refute_dom "#documents_tab p", text: another_edition.title
  end

  view_test "GET features filters documents by document type" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    featuring_edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )
    publication = create(:published_publication, topical_event_documents: [featuring_edition.document])
    call_for_evidence = create(:published_call_for_evidence, topical_event_documents: [featuring_edition.document])

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, type: Publication.model_name.singular }

    assert_response :ok
    assert_select "#documents_tab p", text: publication.title
    refute_dom "#documents_tab p", text: call_for_evidence.title
  end

  view_test "GET features shows the content source options, named after the document type, when the document type allows child pages" do
    parent_type = build_configurable_document_type("parent_type", { "title" => "Mini site", "settings" => { "features" => { "enabled" => true, "display_limit" => 6 }, "allowed_child_document_types" => [{ "document_type" => "child_type" }] } })
    ConfigurableDocumentType.setup_test_types(parent_type.merge(build_configurable_document_type("child_type")))
    featuring_edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "parent_type")

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en }

    assert_response :ok
    assert_select "#documents_tab input[type=radio][name=content_source][value=all][checked]"
    assert_select "#documents_tab label", text: "All GOV.UK content"
    assert_select "#documents_tab input[type=radio][name=content_source][value=child_pages]"
    assert_select "#documents_tab label", text: "This mini site"
  end

  view_test "GET features does not show the content source options when the document type does not allow child pages" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    ConfigurableDocumentType.setup_test_types(topical_event_type)
    featuring_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "topical_event")

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en }

    assert_response :ok
    refute_dom "#documents_tab input[name=content_source]"
  end

  view_test "GET features filters documents to the edition's published child pages when the content source is child pages" do
    parent_type = build_configurable_document_type("parent_type", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 }, "allowed_child_document_types" => [{ "document_type" => "child_type" }] } })
    ConfigurableDocumentType.setup_test_types(parent_type.merge(build_configurable_document_type("child_type")))
    featuring_edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "parent_type")
    published_child = create(:published_standard_edition, :with_organisations, configurable_document_type: "child_type")
    draft_child = create(:draft_standard_edition, :with_organisations, configurable_document_type: "child_type")
    withdrawn_child = create(:withdrawn_standard_edition, :with_organisations, configurable_document_type: "child_type")
    [published_child, draft_child, withdrawn_child].each do |child|
      ParentChildRelationship.create!(parent_edition: featuring_edition, child_document: child.document)
    end
    unrelated_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "child_type")

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, content_source: "child_pages" }

    assert_response :ok
    assert_select "#documents_tab input[type=radio][name=content_source][value=child_pages][checked]"
    assert_select "#documents_tab p", text: published_child.title
    refute_dom "#documents_tab p", text: draft_child.title
    refute_dom "#documents_tab p", text: withdrawn_child.title
    refute_dom "#documents_tab p", text: unrelated_edition.title
  end

  view_test "GET features filters documents to all GOV.UK content when the content source is all" do
    parent_type = build_configurable_document_type("parent_type", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 }, "allowed_child_document_types" => [{ "document_type" => "child_type" }] } })
    ConfigurableDocumentType.setup_test_types(parent_type.merge(build_configurable_document_type("child_type")))
    featuring_edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "parent_type")
    published_child = create(:published_standard_edition, :with_organisations, configurable_document_type: "child_type")
    ParentChildRelationship.create!(parent_edition: featuring_edition, child_document: published_child.document)
    unrelated_edition = create(:published_standard_edition, :with_organisations, configurable_document_type: "child_type")

    login_as :managing_editor
    get :features, params: { id: featuring_edition.id, locale: :en, content_source: "all" }

    assert_response :ok
    assert_select "#documents_tab p", text: published_child.title
    assert_select "#documents_tab p", text: unrelated_edition.title
  end

  view_test "GET features renders the offsite links tab with offsite links created on the edition" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )
    offsite_link_1 = create(:offsite_link, :for_standard_edition, editions: [edition], title: "Offsite Link 1")
    offsite_link_2 = create(:offsite_link, :for_standard_edition, editions: [edition], title: "Offsite Link 2")

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }

    assert_response :ok
    assert_select "#non_govuk_government_links_tab p", offsite_link_1.title
    assert_select "#non_govuk_government_links_tab p", offsite_link_2.title
  end

  view_test "GET features filters out already featured offsite links from the offsite links tab" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    featured_offsite_link = create(:offsite_link, :for_standard_edition, editions: [edition], title: "Offsite Link 1")
    unfeatured_offsite_link = create(:offsite_link, :for_standard_edition, editions: [edition], title: "Offsite Link 2")
    feature_list = edition.feature_lists.create!(locale: edition.primary_locale)
    create(:feature, feature_list:, offsite_link: featured_offsite_link)

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }

    assert_response :ok
    assert_select "#non_govuk_government_links_tab p", unfeatured_offsite_link.title
    refute_dom "#non_govuk_government_links_tab p", featured_offsite_link.title
  end

  view_test "GET features renders the currently featured tab with featured offsite links" do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true, "display_limit" => 6 } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))

    edition = create(
      :published_standard_edition,
      :with_organisations,
      configurable_document_type: "topical_event",
    )

    featured_offsite_link = create(:offsite_link, :for_standard_edition, editions: [edition])
    unfeatured_offsite_link = create(:offsite_link, :for_standard_edition, editions: [edition], title: "Unfeatured offsite link")

    feature_list = edition.feature_lists.create!(locale: edition.primary_locale)
    create(:feature, feature_list:, offsite_link: featured_offsite_link)

    login_as :managing_editor
    get :features, params: { id: edition.id, locale: :en }
    assert_response :ok
    assert_select "#currently_featured_tab p", text: featured_offsite_link.title
    refute_dom "#currently_featured_tab p", text: unfeatured_offsite_link.title
  end

  view_test "GET child_pages links the add new child page button straight to the form when only one child type is allowed" do
    child_page_type = build_configurable_document_type("mini_site_landing", {
      "settings" => { "allowed_child_document_types" => [{ "document_type" => "some_child_type" }] },
    })
    ConfigurableDocumentType.setup_test_types(child_page_type)
    @feature_flags.switch!(:mini_sites, true)

    edition = create(:standard_edition, configurable_document_type: "mini_site_landing")

    login_as :managing_editor
    get :child_pages, params: { id: edition.id }

    assert_response :success
    assert_select "h2", text: "Child pages"
    assert_select "p", text: "Child pages can be added to the navigation menu or featured section."
    assert_select "a[href=?]", new_admin_standard_edition_path(configurable_document_type: "some_child_type", parent_edition_id: edition.id), text: "Add new child page"
  end

  view_test "GET child_pages links the add new child page button to the new document screen when several child types are allowed" do
    child_page_type = build_configurable_document_type("test_type_with_child_pages", {
      "settings" => { "allowed_child_document_types" => [{ "document_type" => "some_child_type" }, { "document_type" => "another_child_type" }] },
    })
    ConfigurableDocumentType.setup_test_types(child_page_type)

    edition = create(:standard_edition, configurable_document_type: "test_type_with_child_pages")

    login_as :managing_editor
    get :child_pages, params: { id: edition.id }

    assert_response :success
    assert_select "a[href=?]", admin_new_document_path(parent_edition_id: edition.id), text: "Add new child page"
  end

  view_test "GET child_pages returns a 404 for documents that don't support child pages" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))
    edition = create(:standard_edition, configurable_document_type: "test_type")

    get :child_pages, params: { id: edition.id }

    assert_response :not_found
    assert_template "admin/errors/not_found"
  end

  view_test "GET child_pages renders the Child pages tab for documents that support child pages" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    edition = create(:standard_edition, configurable_document_type: "test_type")

    get :child_pages, params: { id: edition.id }

    assert_response :ok
    assert_template "child_pages"
  end

  view_test "GET features returns a 404 for documents that don't support features" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "features" => { "enabled" => false } },
    }))
    edition = create(:standard_edition, configurable_document_type: "test_type")

    get :features, params: { id: edition.id, locale: :en }

    assert_response :not_found
    assert_template "admin/errors/not_found"
  end

  view_test "GET navigation returns a 404 for documents that don't support navigation" do
    edition_without_navigation_type = build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => false },
    })
    ConfigurableDocumentType.setup_test_types(edition_without_navigation_type)

    edition = create(:standard_edition, configurable_document_type: "test_type")
    login_as :managing_editor

    get :navigation, params: { id: edition.id }

    assert_response :not_found
  end

  view_test "GET navigation shows correct message for a standard edition with no child pages" do
    edition_with_navigation_type = build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true },
    })
    ConfigurableDocumentType.setup_test_types(edition_with_navigation_type)

    edition = create(:standard_edition, configurable_document_type: "test_type")
    login_as :managing_editor

    get :navigation, params: { id: edition.id }

    assert_response :success
    assert_select "div", "There are no child pages."
  end

  view_test "GET navigation shows the 'Add navigation menu' button for a standard edition with  child pages" do
    edition_with_navigation_type = build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "some_child_type" }] },
    })

    ConfigurableDocumentType.setup_test_types(edition_with_navigation_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, title: "This child")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    login_as :managing_editor

    get :navigation, params: { id: parent_edition.id }

    assert_response :success
    assert_select "a[href=?]", edit_admin_standard_edition_navigation_path(parent_edition), text: "Add navigation menu"
    assert_select "a", text: "Remove menu", count: 0
  end

  view_test "GET navigation shows the 'Update navigation menu' button when there are navigation items" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child_edition.document)
    login_as :writer

    get :navigation, params: { id: parent_edition.id }

    assert_response :success
    assert_select "a[href=?]", edit_admin_standard_edition_navigation_path(parent_edition), text: "Update navigation menu"
    assert_select "a", text: "Add navigation menu", count: 0
    assert_select "a[href=?]", confirm_destroy_admin_standard_edition_navigation_path(parent_edition), text: "Remove menu"
  end

  view_test "GET navigation does not show the navigation menu button when the edition is not editable" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child in navigation")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    get :navigation, params: { id: parent_edition.id }

    assert_response :success
    assert_select "td", text: "Child in navigation"
    assert_select "a", text: "Update navigation menu", count: 0
    assert_select "a", text: "Add navigation menu", count: 0
    assert_select "a", text: "Remove menu", count: 0
  end

  view_test "GET navigation lists the navigation items" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition, title: "Child in navigation")
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
    create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child_edition.document)

    get :navigation, params: { id: parent_edition.id }

    assert_response :success
    assert_select "td", text: "Child in navigation"
  end

  view_test "GET navigation does not list navigation items the user cannot see" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "navigation_enabled" => true, "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    parent_edition = create(:draft_standard_edition)
    visible_child = create(:draft_standard_edition, title: "Visible child")
    hidden_child = create(:draft_standard_edition, :access_limited_by_organisations, title: "Hidden child")
    [visible_child, hidden_child].each do |child_edition|
      ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)
      create(:navigation_item, navigation_edition: parent_edition.navigation_edition, child_document: child_edition.document)
    end

    get :navigation, params: { id: parent_edition.id }

    assert_response :success
    assert_select "td", text: "Visible child"
    assert_select "td", text: "Hidden child", count: 0
  end

  view_test "PATCH update respects a provided safe relative redirect_to path" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(
      :draft_standard_edition,
      :with_organisations,
      configurable_document_type: "test_type",
      title: "Title",
      summary: "Summary",
    )

    # Make update succeed without invoking the service layer
    @controller.stubs(:updater).returns(stub(can_perform?: true, perform!: true, failure_reason: nil))
    StandardEdition.any_instance.stubs(:save_as).with(current_user).returns(true)

    custom_path = admin_edition_images_path(edition) # => /government/admin/editions/:id/images

    patch :update, params: {
      id: edition.id,
      # minimal permitted attrs to avoid strong params rejection
      edition: { title: edition.title, summary: edition.summary, configurable_document_type: "test_type" },
      redirect_to: custom_path,
      save: "save",
    }

    assert_redirected_to custom_path
  end

  view_test "PATCH update does not allow open redirects and falls back to edit page" do
    configurable_document_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(
      :draft_standard_edition,
      :with_organisations,
      configurable_document_type: "test_type",
      title: "Title",
      summary: "Summary",
    )

    @controller.stubs(:updater).returns(stub(can_perform?: true, perform!: true, failure_reason: nil))
    StandardEdition.any_instance.stubs(:save_as).with(current_user).returns(true)

    fallback_path = edit_admin_standard_edition_path(edition)

    patch :update, params: {
      id: edition.id,
      edition: { title: edition.title, summary: edition.summary, configurable_document_type: "test_type" },
      redirect_to: "https://evil.example/phish",
      save: "save",
    }

    assert_redirected_to fallback_path
  end

  view_test "PATCH update redirects back to the same tab when saving from a non-default tab" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   title: "Title", summary: "Summary")
    @controller.stubs(:updater).returns(stub(can_perform?: true, perform!: true, failure_reason: nil))
    StandardEdition.any_instance.stubs(:save_as).with(current_user, validate: false).returns(true)

    patch :update, params: {
      id: edition.id,
      edition: { title: edition.title, summary: edition.summary, configurable_document_type: "test_type" },
      current_tab: "extra_fields",
      save: "save",
    }

    assert_redirected_to edit_admin_standard_edition_path(edition, current_tab: "extra_fields")
  end

  view_test "PATCH update preserves the current tab when re-rendering after validation failure" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type(validations: {
      "presence" => {
        "attributes" => %w[sidebar],
      },
    }))
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   title: "Title", summary: "Summary", block_content: { "sidebar" => "My sidebar content" })

    get :edit, params: { id: edition, current_tab: "extra_fields" }
    assert_select "textarea[name='edition[block_content][sidebar]']", text: "My sidebar content"

    patch :update, params: {
      id: edition.id,
      edition: {
        title: "",
        summary: edition.summary,
        configurable_document_type: "test_type",
        block_content: { sidebar: "" },
      },
      current_tab: "extra_fields",
      save: "save",
    }

    assert_template :edit
    assert_select "input[type=hidden][name=current_tab][value=extra_fields]"
    assert_select "textarea[name='edition[block_content][sidebar]']", text: ""
  end

  test "PATCH update calls updater.perform! after a successful tab save" do
    updater = stub(can_perform?: true, failure_reason: nil)
    updater.expects(:perform!).once
    @controller.stubs(:updater).returns(updater)

    ConfigurableDocumentType.setup_test_types(tabbed_document_type)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   title: "Title", summary: "Summary")

    patch :update, params: {
      id: edition.id,
      edition: { title: edition.title, summary: edition.summary, configurable_document_type: "test_type" },
      current_tab: "extra_fields",
      save: "save",
    }
  end

  view_test "PATCH update shows an error when every nation applicability checkbox is unticked" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type_with_nation_applicability)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   block_content: { "body" => "Foo", "nation_applicability" => { "selected" => %w[all] } })
    @controller.stubs(:updater).returns(stub(can_perform?: true, failure_reason: nil))

    patch :update, params: {
      id: edition,
      edition: {
        block_content: { nation_applicability: { selected: [""] } },
      },
    }

    assert_template :edit
    assert_select ".govuk-error-summary__body", text: /you must select whether this content applies to all UK nations or which nations it does not apply to/
    assert_equal({ "selected" => %w[all] }, edition.reload[:block_content]["nation_applicability"])
  end

  test "PATCH update from another tab does not clear nation applicability" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type_with_nation_applicability)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   block_content: { "body" => "Body", "nation_applicability" => { "selected" => %w[all] } })
    @controller.stubs(:updater).returns(stub(can_perform?: true, perform!: true, failure_reason: nil))

    patch :update, params: {
      id: edition,
      current_tab: "extra_fields",
      save: "save",
      edition: { title: edition.title, summary: edition.summary, block_content: { sidebar: "Sidebar" } },
    }

    assert_redirected_to edit_admin_standard_edition_path(edition, current_tab: "extra_fields")
    assert_equal({ "selected" => %w[all] }, edition.reload[:block_content]["nation_applicability"])
  end

  view_test "POST create refuses a page without a parent when its type requires one" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "requires_parent" => true } }))

    assert_no_difference("StandardEdition.count") do
      post :create, params: { edition: { configurable_document_type: "test_type", title: "Parentless", summary: "Summary", previously_published: false, lead_organisation_ids: [@organisation.id], block_content: { "field_attribute" => "Body" } } }
    end

    assert_template "admin/editions/new"
    assert_select ".govuk-error-summary__body", text: /Parent edition must be set. Create this page from its parent page/
  end

  view_test "PATCH update refuses to set a parent on an existing edition" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type", block_content: { body: "Body" })

    patch :update, params: { id: edition, current_tab: "documents", edition: { title: edition.title, summary: edition.summary, parent_edition_id: edition.id } }

    assert_response :ok
    assert_select ".govuk-error-summary__body", text: /Parent edition cannot be changed after the page has been created/
    assert_not ParentChildRelationship.exists?(child_document: edition.document)
  end

  view_test "GET edit renders hidden current_tab field for the default tab when document type defines tabs" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type)
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type")

    get :edit, params: { id: edition }

    assert_response :ok
    assert_select "input[type=hidden][name=current_tab][value=documents]"
  end

  view_test "GET edit shows validation errors on page load for an invalid tab" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type(validations: {
      "presence" => {
        "attributes" => %w[body],
      },
    }))
    edition = create(:draft_standard_edition, :with_organisations, configurable_document_type: "test_type",
                                                                   block_content: { body: "Valid body" })
    edition.translation.update_column(:block_content, { "body" => "" })

    get :edit, params: { id: edition, current_tab: "documents" }

    assert_response :ok
    assert_select ".govuk-error-summary__body", text: "Body cannot be blank"
  end

  test "GET edit runs validation against a fresh copy of an edition from the database, not the in-memory version" do
    ConfigurableDocumentType.setup_test_types(tabbed_document_type)
    edition = create(:draft_standard_edition, :with_organisations,
                     configurable_document_type: "test_type",
                     block_content: { body: "original" })

    edition.translation.update_column(:block_content, { "body" => "updated in db" })

    db_edition = @controller.send(:load_edition_from_database, edition)
    assert_equal "updated in db", db_edition.block_content["body"]

    get :edit, params: { id: edition, current_tab: "documents" }

    # build_edition_dependencies action on the edit route creates an in-memory review_reminder placeholder.
    # Tab validation must not call edition.valid? on @edition directly, otherwise
    # that placeholder gets validated and its errors leak into the rendered form.
    assert assigns(:edition).document.review_reminder.errors.empty?
  end

  view_test "POST create surfaces Publishing API validation error if save_draft fails" do
    error_hash = {
      "error" => {
        "code" => 422,
        "message" => "Base path /guidance/test is already reserved by manuals-publisher",
        "error_code" => "base_path_already_in_use",
        "fields" => {
          "base_path" => [
            {
              "error" => "/guidance/test is already reserved by manuals-publisher",
              "code" => "base_path_already_in_use",
            },
          ],
        },
      },
    }
    Whitehall::PublishingApi.expects(:save_draft).raises(Whitehall::UnpublishableInstanceError.new(error_hash["error"]["message"]))

    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "test_attribute" => {
              "title" => "Test attribute",
              "block" => "default_string",
              "attribute_path" => %w[block_content test_attribute],
              "translatable" => true,
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "test_attribute" => {
            "type" => "string",
          },
        },
        "validations" => {
          "presence" => {
            "attributes" => %w[test_attribute],
          },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    post :create, params: {
      edition: {
        configurable_document_type: "test_type",
        title: "Foo",
        summary: "Bar",
        block_content: {
          "test_attribute" => "foo",
        },
        previously_published: false,
      },
    }

    assert_template "admin/editions/new"
    assert_select ".gem-c-error-alert", text: "Base path /guidance/test is already reserved by manuals-publisher"
  end

  view_test "POST create re-renders the new edition template with the submitted block content and errors if the form is invalid" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "test_attribute" => {
              "title" => "Test attribute",
              "block" => "default_string",
              "attribute_path" => %w[block_content test_attribute],
              "translatable" => true,
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "test_attribute" => {
            "type" => "string",
          },
        },
        "validations" => {
          "presence" => {
            "attributes" => %w[test_attribute],
          },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    block_content = {
      "test_attribute" => "",
    }
    post :create, params: { edition: { configurable_document_type: "test_type", block_content: } }
    assert_template "admin/editions/new"
    assert_select "input#edition_test_attribute"
    assert_select "a[href=\"#edition_test_attribute\"]", text: "Test attribute cannot be blank"
    assert_select ".govuk-error-message", text: "Error: Test attribute cannot be blank"
  end

  test "GET show sets @invalid_tab_forms with the keys and labels of tabs that fail validation" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_tab" => {
          "dynamic" => true,
          "label" => "Extra tab",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
        "validations" => {
          "presence" => { "attributes" => %w[body sidebar] },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations,
                     configurable_document_type: "test_type",
                     title: "Title", summary: "Summary",
                     block_content: { body: "Content", sidebar: "Content" })
    edition.translations.update_all(block_content: { body: "", sidebar: "" }) # needed to put the data in bad state

    get :show, params: { id: edition }

    invalid_tab_keys = assigns(:invalid_tab_forms).map { |tab| tab[:tab_key] }
    assert_includes invalid_tab_keys, "documents"
    assert_includes invalid_tab_keys, "extra_tab"
  end

  test "GET show sets @invalid_tab_forms as empty when all form tabs are valid" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_tab" => {
          "dynamic" => true,
          "label" => "Extra tab",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
        "validations" => {
          "presence" => { "attributes" => %w[body sidebar] },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations,
                     configurable_document_type: "test_type",
                     title: "Title", summary: "Summary",
                     block_content: { body: "Some content", sidebar: "Some sidebar" })
    edition.save!

    get :show, params: { id: edition }

    assert_empty assigns(:invalid_tab_forms)
  end

  view_test "GET show renders errors in the summary sidebar when there are invalid tab forms" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_tab" => {
          "dynamic" => true,
          "label" => "Extra tab",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
        "validations" => {
          "presence" => { "attributes" => %w[body sidebar] },
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition, :with_organisations,
                     configurable_document_type: "test_type",
                     title: "Title", summary: "Summary",
                     block_content: { body: "Some content", sidebar: "Some sidebar" })
    edition.translations.update_all(block_content: { body: "", sidebar: "" }) # needed to put the data in bad state

    get :show, params: { id: edition }

    assert_select "a", text: "Extra tab tab is invalid"
  end

  view_test "GET :show renders warning when document is not tagged to the new taxonomy, and when taxons are required" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "settings" => {
        "taxon" => {
          "enabled" => true,
          "required" => true,
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition)
    stub_publishing_api_expanded_links_with_taxons(edition.content_id, [])

    get :show, params: { id: edition }

    assert_select ".govuk-warning-text", /You need to add topic tags before you can publish this document./
  end

  view_test "GET :show does not render warning when document is not tagged to the new taxonomy, and when taxons are optional" do
    configurable_document_type = build_configurable_document_type("test_type", {
      "settings" => {
        "taxon" => {
          "enabled" => true,
          "required" => false,
        },
      },
    })
    ConfigurableDocumentType.setup_test_types(configurable_document_type)

    edition = create(:draft_standard_edition)
    stub_publishing_api_expanded_links_with_taxons(edition.content_id, [])

    get :show, params: { id: edition }

    refute_select ".govuk-warning-text", text: /You need to add topic tags before you can publish this document./
  end

  describe "when editing the child pages of parent editions" do
    let(:parent_edition) { create(:draft_standard_edition, configurable_document_type: "test_type") }
    let(:child_edition) { create(:draft_standard_edition, configurable_document_type: "test_type") }
    let!(:relationship) { create(:parent_child_relationship, parent_edition:, child_document: child_edition.document) }

    setup do
      ConfigurableDocumentType.setup_test_types(
        build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] } }),
      )

      # Need to be a departmental editor to schedule
      login_as :departmental_editor
    end

    view_test "GET :show warns that the parent must be published first when the parent is not published" do
      get :show, params: { id: child_edition }

      assert_select ".app-view-summary__sidebar-notices", /You need to publish the parent test type before you can publish this page./
    end

    view_test "GET :show warns that the parent must be unwithdrawn first when the parent is withdrawn" do
      parent_edition.update!(state: :withdrawn)

      get :show, params: { id: child_edition }

      assert_select ".app-view-summary__sidebar-notices", /You need to unwithdraw the parent test type before you can publish this page./

      refute_select ".govuk-button", text: "Force publish"
    end

    describe "when the child has been submitted for second eyes" do
      let(:child_edition) { create(:submitted_standard_edition, configurable_document_type: "test_type", submitter: create(:user)) }

      view_test "GET :show warns that the parent must be unwithdrawn first when the parent is withdrawn and the child has a proposed schedule" do
        parent_edition.update!(state: :withdrawn)
        child_edition.update!(scheduled_publication: 1.day.from_now)

        get :show, params: { id: child_edition }

        assert_select ".app-view-summary__sidebar-notices", /You need to unwithdraw the parent test type before you can publish this page./

        refute_select '.govuk-button[type="submit"]', text: "Schedule"
      end

      view_test "GET :show allows the user to schedule a child when the parent is published" do
        parent_edition.update!(state: :published)
        child_edition.update!(scheduled_publication: 1.day.from_now)

        get :show, params: { id: child_edition }

        refute_select ".app-view-summary__sidebar-notices", text: /You need to unwithdraw the parent test type before you can publish this page./

        assert_select '.govuk-button[type="submit"]', text: "Schedule"
      end

      view_test "GET :show allows the user to publish the child when the parent is published" do
        parent_edition.update!(state: :published)

        get :show, params: { id: child_edition }

        refute_select ".app-view-summary__sidebar-notices", text: /You need to publish the parent/

        assert_select ".govuk-button", text: "Publish"
      end
    end
  end

  test "DELETE destroy redirects a child edition to its parent" do
    parent_edition = create(:draft_standard_edition)
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    delete :destroy, params: { id: child_edition }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

  test "DELETE destroy redirects a child edition to document search if the user cannot see its parent" do
    parent_edition = create(:draft_standard_edition, :access_limited_by_organisations)
    child_edition = create(:draft_standard_edition)
    ParentChildRelationship.create!(parent_edition:, child_document: child_edition.document)

    delete :destroy, params: { id: child_edition }

    assert_redirected_to admin_editions_path
  end

  describe "when the mini_sites feature flag is disabled" do
    setup do
      ConfigurableDocumentType.setup_test_types(
        build_configurable_document_type("mini_site_landing").merge(build_configurable_document_type("mini_site_child")),
      )
      @feature_flags.switch!(:mini_sites, false)
    end

    %w[mini_site_landing mini_site_child].each do |configurable_document_type|
      test "GET :show is forbidden for an existing #{configurable_document_type}" do
        edition = create(:standard_edition, configurable_document_type:)

        get :show, params: { id: edition }

        assert_response :forbidden
      end

      test "GET :edit is forbidden for an existing #{configurable_document_type}" do
        edition = create(:standard_edition, configurable_document_type:)

        get :edit, params: { id: edition }

        assert_response :forbidden
      end

      test "GET :new is forbidden for #{configurable_document_type}" do
        get :new, params: { configurable_document_type: }

        assert_response :forbidden
      end

      test "POST :create is forbidden for #{configurable_document_type}" do
        post :create, params: { edition: { configurable_document_type:, title: "Title", block_content: {} } }

        assert_response :forbidden
        assert_not StandardEdition.exists?(configurable_document_type:)
      end
    end

    test "GET :show is not affected for other configurable document types" do
      ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))
      edition = create(:standard_edition, configurable_document_type: "test_type")

      get :show, params: { id: edition }

      assert_response :success
    end
  end

  describe "when the mini_sites feature flag is enabled" do
    setup do
      ConfigurableDocumentType.setup_test_types(build_configurable_document_type("mini_site_landing"))
      @feature_flags.switch!(:mini_sites, true)
    end

    test "GET :show succeeds for an existing mini_site_landing" do
      edition = create(:standard_edition, configurable_document_type: "mini_site_landing")

      get :show, params: { id: edition }

      assert_response :success
    end

    test "GET :new succeeds for mini_site_landing" do
      get :new, params: { configurable_document_type: "mini_site_landing" }

      assert_response :success
    end
  end

  def setup_convertible_test_types(new_type_organisations: nil)
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("original_type", { "settings" => { "configurable_document_group" => "group_type" } })
        .merge(build_configurable_document_type("new_type", { "settings" => { "configurable_document_group" => "group_type", "organisations" => new_type_organisations } })),
    )
  end

  def historic_draft_standard_edition
    previous_government = create(:previous_government)
    create(:current_government)
    create(:draft_standard_edition, configurable_document_type: "original_type", political: true, government_id: previous_government.id)
  end

  def tabbed_document_type(validations: {})
    config = {
      "forms" => {
        "documents" => {
          "label" => "Document",
          "fields" => {
            "body" => {
              "title" => "Body",
              "block" => "govspeak",
              "attribute_path" => %w[block_content body],
            },
          },
        },
        "extra_fields" => {
          "dynamic" => true,
          "label" => "Extra fields",
          "fields" => {
            "sidebar" => {
              "title" => "Sidebar",
              "block" => "govspeak",
              "attribute_path" => %w[block_content sidebar],
            },
          },
        },
      },
      "schema" => {
        "attributes" => {
          "body" => { "type" => "string" },
          "sidebar" => { "type" => "string" },
        },
      },
    }

    config["schema"]["validations"] = validations if validations.any?

    build_configurable_document_type("test_type", config)
  end

  def tabbed_document_type_with_nation_applicability
    tabbed_document_type(validations: { "nation_applicability" => { "attributes" => %w[nation_applicability] } }).deep_merge(
      "test_type" => {
        "forms" => {
          "documents" => {
            "fields" => {
              "nation_applicability" => {
                "title" => "Excluded nations",
                "block" => "default_checkboxes",
                "attribute_path" => %w[block_content nation_applicability],
                "items" => [
                  { "label" => "Applies to all UK nations", "value" => "all" },
                  { "label" => "Does not apply to England", "value" => "england" },
                ],
              },
            },
          },
        },
        "schema" => { "attributes" => { "nation_applicability" => { "type" => "object" } } },
      },
    )
  end
end
