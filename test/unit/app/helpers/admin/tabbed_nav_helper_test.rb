require "test_helper"

class Admin::TabbedNavHelperTest < ActionView::TestCase
  include Rails.application.routes.url_helpers
  include Admin::EditionRoutesHelper

  def current_user
    @user
  end

  setup do
    @user = create(:user)
  end

  test "#secondary_navigation_tabs_items for persisted consultations with no attachments" do
    consultation = build_stubbed(:consultation)

    expected_output = [
      {
        label: "Document",
        href: edit_admin_edition_path(consultation),
        current: false,
      },
      {
        label: "Attachments ",
        href: admin_edition_attachments_path(consultation),
        current: false,
      },
      {
        label: "Images ",
        href: admin_edition_images_path(consultation),
        current: false,
      },
      {
        label: "Public feedback",
        href: admin_consultation_public_feedback_path(consultation),
        current: true,
      },
      {
        label: "Final outcome",
        href: admin_consultation_outcome_path(consultation),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(consultation, admin_consultation_public_feedback_path(consultation))
  end

  test "#secondary_navigation_tabs_items for persisted consultations with attachments" do
    consultation = build_stubbed(:consultation)
    consultation.stubs(:attachments).returns([build_stubbed(:file_attachment), build_stubbed(:file_attachment)])

    expected_output = [
      {
        label: "Document",
        href: edit_admin_edition_path(consultation),
        current: false,
      },
      {
        label: "Attachments <span class=\"govuk-tag govuk-tag--grey\">2</span>",
        href: admin_edition_attachments_path(consultation),
        current: false,
      },
      {
        label: "Images ",
        href: admin_edition_images_path(consultation),
        current: false,
      },
      {
        label: "Public feedback",
        href: admin_consultation_public_feedback_path(consultation),
        current: false,
      },
      {
        label: "Final outcome",
        href: admin_consultation_outcome_path(consultation),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(consultation, admin_consultation_outcome_path(consultation))
  end

  test "#secondary_navigation_tabs_items for persisted consultations with images" do
    consultation = build_stubbed(:consultation)
    consultation.stubs(:images).returns([build_stubbed(:image)])

    expected_output = [
      {
        label: "Document",
        href: edit_admin_edition_path(consultation),
        current: false,
      },
      {
        label: "Attachments ",
        href: admin_edition_attachments_path(consultation),
        current: false,
      },
      {
        label: "Images <span class=\"govuk-tag govuk-tag--grey\">1</span>",
        href: admin_edition_images_path(consultation),
        current: false,
      },
      {
        label: "Public feedback",
        href: admin_consultation_public_feedback_path(consultation),
        current: false,
      },
      {
        label: "Final outcome",
        href: admin_consultation_outcome_path(consultation),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(consultation, admin_consultation_outcome_path(consultation))
  end

  test "#secondary_navigation_tabs_items for persisted document collections with page level notifications" do
    document_collection = build_stubbed(:document_collection)

    expected_output = [
      {
        label: "Document",
        href: edit_admin_edition_path(document_collection),
        current: false,
      },
      {
        label: "Collections",
        href: admin_document_collection_groups_path(document_collection),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(document_collection, admin_document_collection_groups_path(document_collection))
  end

  test "#secondary_navigation_tabs_items for persisted document collections with topic level notifications" do
    document_collection = build_stubbed(:document_collection, taxonomy_topic_email_override: "some-content-id")

    expected_output = [
      {
        label: "Document",
        href: edit_admin_edition_path(document_collection),
        current: false,
      },
      {
        label: "Collections",
        href: admin_document_collection_groups_path(document_collection),
        current: true,
      },
      {
        label: "Email notifications",
        href: admin_document_collection_edit_email_subscription_path(document_collection),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(document_collection, admin_document_collection_groups_path(document_collection))
  end

  test "#secondary_navigation_tabs_items for persisted editions which do not allow attachments" do
    %i[fatality_notice speech].each do |type|
      edition = build_stubbed(type)

      expected_output = [
        {
          label: "Document",
          href: edit_admin_edition_path(edition),
          current: true,
        },
        {
          label: "Images ",
          href: admin_edition_images_path(edition),
          current: false,
        },
      ]

      assert_equal expected_output, secondary_navigation_tabs_items(edition, edit_admin_edition_path(edition))
    end
  end

  test "#secondary_navigation_tabs_items for persisted editions which do not allow images" do
    %i[corporate_information_page].each do |type|
      edition = build_stubbed(type)

      expected_output = [
        {
          label: "Document",
          href: edit_admin_edition_path(edition),
          current: true,
        },
        {
          label: "Attachments ",
          href: admin_edition_attachments_path(edition),
          current: false,
        },
      ]

      assert_equal expected_output, secondary_navigation_tabs_items(edition, edit_admin_edition_path(edition))
    end
  end

  test "#secondary_navigation_tabs_items for other persisted edition types with no attachments or images" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "file_attachments_enabled" => true, "images" => { "enabled" => true } }, "forms" => { "attachments" => { "hardcoded_tab" => "attachments" }, "images" => { "hardcoded_tab" => "images" } } }))

    %i[detailed_guide publication standard_edition].each do |type|
      if type == :corporate_information_page
        organisation = build_stubbed(:organisation)
        edition = build_stubbed(type, organisation:)
      else
        edition = build_stubbed(type)
      end

      expected_output = [
        {
          label: "Document",
          href: tab_url_for_edition(edition),
          current: true,
        },
        {
          label: "Attachments ",
          href: admin_edition_attachments_path(edition),
          current: false,
        },
        {
          label: "Images ",
          href: admin_edition_images_path(edition),
          current: false,
        },
      ]

      assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
    end
  end

  test "#secondary_navigation_tabs_items for standard editions with features enabled" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "features" => { "enabled" => true } }, "forms" => { "features" => { "hardcoded_tab" => "features" } } }))

    edition = build_stubbed(:standard_edition, primary_locale: "cy")

    expected_output = [
      {
        label: "Document",
        href: tab_url_for_edition(edition),
        current: true,
      },
      {
        label: "Featured",
        href: features_admin_standard_edition_path(edition, locale: "cy"),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
  end

  test "#secondary_navigation_tabs_items for other persisted edition types with attachments and images" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "file_attachments_enabled" => true, "images" => { "enabled" => true } }, "forms" => { "attachments" => { "hardcoded_tab" => "attachments" }, "images" => { "hardcoded_tab" => "images" } } }))

    %i[detailed_guide publication standard_edition].each do |type|
      if type == :corporate_information_page
        organisation = build_stubbed(:organisation)
        edition = build_stubbed(type, organisation:)
      else
        edition = build_stubbed(type)
      end

      edition.stubs(:attachments).returns([build_stubbed(:file_attachment), build_stubbed(:file_attachment)])
      edition.stubs(:images).returns([build_stubbed(:image)])

      expected_output = [
        {
          label: "Document",
          href: tab_url_for_edition(edition),
          current: true,
        },
        {
          label: "Attachments <span class=\"govuk-tag govuk-tag--grey\">2</span>",
          href: admin_edition_attachments_path(edition),
          current: false,
        },
        {
          label: "Images <span class=\"govuk-tag govuk-tag--grey\">1</span>",
          href: admin_edition_images_path(edition),
          current: false,
        },
      ]

      assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
    end
  end

  test "#secondary_navigation_tabs_items for non-persisted editions" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    %i[consultation corporate_information_page detailed_guide document_collection fatality_notice publication speech standard_edition].each do |type|
      if type == :corporate_information_page
        organisation = build_stubbed(:organisation)
        edition = build(type, organisation:)
      else
        edition = build(type)
      end

      expected_output = []

      assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
    end
  end

  test "#secondary_navigation_tabs_items for policy groups with no attachments" do
    policy_group = build_stubbed(:policy_group)

    expected_output = [
      {
        label: "Group",
        href: edit_admin_policy_group_path(policy_group),
        current: true,
      },
      {
        label: "Attachments ",
        href: admin_policy_group_attachments_path(policy_group),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(policy_group, edit_admin_policy_group_path(policy_group))
  end

  test "#secondary_navigation_tabs_items for policy groups with attachments" do
    policy_group = build_stubbed(:policy_group)
    policy_group.stubs(:attachments).returns([build_stubbed(:file_attachment), build_stubbed(:file_attachment)])

    expected_output = [
      {
        label: "Group",
        href: edit_admin_policy_group_path(policy_group),
        current: false,
      },
      {
        label: "Attachments <span class=\"govuk-tag govuk-tag--grey\">2</span>",
        href: admin_policy_group_attachments_path(policy_group),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(policy_group, admin_policy_group_attachments_path(policy_group))
  end

  test "#secondary_navigation_tabs_items for people" do
    person = build_stubbed(:person)

    expected_output = [
      {
        label: "Details",
        href: admin_person_path(person),
        current: false,
      },
      {
        label: "Translations",
        href: admin_person_translations_path(person),
        current: false,
      },
      {
        label: "Historical accounts",
        href: admin_person_historical_accounts_path(person),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(person, admin_person_historical_accounts_path(person))
  end

  test "#secondary_navigation_tabs_items for document collection groups" do
    document_collection = build_stubbed(:document_collection)
    group = build_stubbed(:document_collection_group, document_collection:)

    expected_output = [
      {
        label: "Documents",
        href: admin_document_collection_group_document_collection_group_memberships_path(document_collection, group),
        current: false,
      },
      {
        label: "Group details",
        href: admin_document_collection_group_path(document_collection, group),
        current: true,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(group, admin_document_collection_group_path(document_collection, group))
  end

  test "#secondary_navigation_tabs_items for worldwide organisations" do
    edition = build_stubbed(:worldwide_organisation)

    expected_output = [
      {
        label: "Document",
        href: edit_admin_worldwide_organisation_path(edition),
        current: true,
      },
      {
        label: "Attachments ",
        href: admin_edition_attachments_path(edition),
        current: false,
      },
      {
        label: "Offices",
        href: admin_worldwide_organisation_worldwide_offices_path(edition),
        current: false,
      },
      {
        label: "Pages",
        href: admin_worldwide_organisation_pages_path(edition),
        current: false,
      },
      {
        label: "Social media accounts",
        href: admin_edition_social_media_accounts_path(edition),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, edit_admin_worldwide_organisation_path(edition))
  end

  test "#secondary_navigation_tabs_items for StandardEdition with tabs does not highlight any config-driven tab when on a legacy tab" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "images" => { "enabled" => true }, "features" => { "enabled" => true } },
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "images" => { "hardcoded_tab" => "images" },
        "social_media_accounts" => {
          "dynamic" => true,
          "label" => "Social media accounts",
          "fields" => {
            "social_media_links" => { "title" => "Social media links", "block" => "default_string" },
          },
        },
      },
    }))

    edition = build_stubbed(:standard_edition)
    images_path = admin_edition_images_path(edition)

    # User is on the Images tab — no current_tab param, path is the images page
    result = secondary_navigation_tabs_items(edition, images_path)

    document_tab = result.find { |item| item[:label] == "Document" }
    social_media_tab = result.find { |item| item[:label] == "Social media accounts" }
    images_tab = result.find { |item| item[:label].include?("Images") }

    assert_not document_tab[:current], "Document tab should not be highlighted when on Images page"
    assert_not social_media_tab[:current], "Social media tab should not be highlighted when on Images page"
    assert images_tab[:current], "Images tab should be highlighted when on Images page"
  end

  test "#secondary_navigation_tabs_items for worldwide organisation pages" do
    page = build_stubbed(:worldwide_organisation_page)

    expected_output = [
      {
        label: "Page",
        href: edit_admin_worldwide_organisation_page_path(page.edition, page),
        current: true,
      },
      {
        label: "Attachments ",
        href: admin_worldwide_organisation_page_attachments_path(page),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(page, edit_admin_worldwide_organisation_page_path(page.edition, page))
  end

  test "#secondary_navigation_tabs_items for StandardEdition with tabs generates config-driven nav items" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "social_media_accounts" => {
          "label" => "Social media accounts",
          "dynamic" => true,
          "fields" => {
            "social_media_links" => { "title" => "Social media links", "block" => "default_string" },
          },
        },
        "related_content" => {
          "label" => "Related content",
          "dynamic" => true,
          "fields" => {
            "related_links" => { "title" => "Related links", "block" => "default_string" },
          },
        },
      },
    }))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    expected_output = [
      { label: "Document", href: base_url, current: true },
      { label: "Social media accounts", href: "#{base_url}?current_tab=social_media_accounts", current: false },
      { label: "Related content", href: "#{base_url}?current_tab=related_content", current: false },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, base_url)
  end

  test "#secondary_navigation_tabs_items for StandardEdition with tabs marks the correct tab as current" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "social_media_accounts" => {
          "dynamic" => true,
          "label" => "Social media accounts",
          "fields" => {
            "social_media_links" => { "title" => "Social media links", "block" => "default_string" },
          },
        },
        "related_content" => {
          "dynamic" => true,
          "label" => "Related content",
          "fields" => {
            "related_links" => { "title" => "Related links", "block" => "default_string" },
          },
        },
      },
    }))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    expected_output = [
      { label: "Document", href: base_url, current: false },
      { label: "Social media accounts", href: "#{base_url}?current_tab=social_media_accounts", current: true },
      { label: "Related content", href: "#{base_url}?current_tab=related_content", current: false },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, base_url, "social_media_accounts")
  end

  test "#secondary_navigation_tabs_items for StandardEdition without tabs falls back to legacy Document tab" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    expected_output = [
      { label: "Document", href: base_url, current: true },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, base_url)
  end

  test "#secondary_navigation_tabs_items for standard editions does not infer tabs from settings" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [{ "document_type" => "child_type" }],
        "navigation_enabled" => true,
        "file_attachments_enabled" => true,
        "features" => { "enabled" => true },
        "images" => { "enabled" => true },
      },
    }))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    assert_equal [{ label: "Document", href: base_url, current: true }], secondary_navigation_tabs_items(edition, base_url)
  end

  test "#secondary_navigation_tabs_items for standard editions with child document configured" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "allowed_child_document_types" => [{ "document_type" => "child_type" }] }, "forms" => { "child_pages" => { "hardcoded_tab" => "child_pages" } } }))

    edition = build_stubbed(:standard_edition)

    expected_output = [
      {
        label: "Document",
        href: tab_url_for_edition(edition),
        current: true,
      },
      {
        label: "Child pages",
        href: child_pages_admin_standard_edition_path(edition),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
  end

  test "#secondary_navigation_tabs_items for standard editions with navigation configured" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", { "settings" => { "navigation_enabled" => "true" }, "forms" => { "navigation" => { "hardcoded_tab" => "navigation" } } }))

    edition = build_stubbed(:standard_edition)

    expected_output = [
      {
        label: "Document",
        href: tab_url_for_edition(edition),
        current: true,
      },
      {
        label: "Navigation",
        href: navigation_admin_standard_edition_path(edition),
        current: false,
      },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
  end

  test "#secondary_navigation_tabs_items for StandardEdition with hardcoded tabs orders every tab as defined in the config" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [{ "document_type" => "child_type" }],
        "navigation_enabled" => true,
        "features" => { "enabled" => true },
        "images" => { "enabled" => true },
      },
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "child_pages" => { "hardcoded_tab" => "child_pages" },
        "navigation" => { "hardcoded_tab" => "navigation" },
        "features" => { "hardcoded_tab" => "features" },
        "images" => { "hardcoded_tab" => "images" },
        "social_media_accounts" => {
          "dynamic" => true,
          "label" => "Social media accounts",
          "fields" => {
            "social_media_links" => { "title" => "Social media links", "block" => "default_string" },
          },
        },
      },
    }))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    expected_output = [
      { label: "Document", href: base_url, current: true },
      { label: "Child pages", href: child_pages_admin_standard_edition_path(edition), current: false },
      { label: "Navigation", href: navigation_admin_standard_edition_path(edition), current: false },
      { label: "Featured", href: features_admin_standard_edition_path(edition, locale: edition.primary_locale), current: false },
      { label: "Images ", href: admin_edition_images_path(edition), current: false },
      { label: "Social media accounts", href: "#{base_url}?current_tab=social_media_accounts", current: false },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, base_url)
  end

  test "#secondary_navigation_tabs_items for StandardEdition with hardcoded tabs only shows the tabs declared in the config" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "file_attachments_enabled" => true,
        "features" => { "enabled" => true },
        "images" => { "enabled" => true },
      },
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "images" => { "hardcoded_tab" => "images" },
      },
    }))

    edition = build_stubbed(:standard_edition)
    base_url = tab_url_for_edition(edition)

    expected_output = [
      { label: "Document", href: base_url, current: true },
      { label: "Images ", href: admin_edition_images_path(edition), current: false },
    ]

    assert_equal expected_output, secondary_navigation_tabs_items(edition, base_url)
  end

  test "#secondary_navigation_tabs_items for StandardEdition with hardcoded tabs highlights the hardcoded tab being viewed" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "features" => { "hardcoded_tab" => "features" },
      },
    }))

    edition = build_stubbed(:standard_edition)
    features_path = features_admin_standard_edition_path(edition, locale: edition.primary_locale)

    result = secondary_navigation_tabs_items(edition, features_path)

    assert_not result.find { |item| item[:label] == "Document" }[:current]
    assert result.find { |item| item[:label] == "Featured" }[:current]
  end

  test "#secondary_navigation_tabs_items for StandardEdition with an attachments hardcoded tab includes the attachment count" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "forms" => {
        "documents" => {
          "fields" => {
            "body" => { "title" => "Body", "block" => "govspeak" },
          },
        },
        "attachments" => { "hardcoded_tab" => "attachments" },
      },
    }))

    edition = build_stubbed(:standard_edition)
    edition.stubs(:attachments).returns(stub(count: 2))

    result = secondary_navigation_tabs_items(edition, tab_url_for_edition(edition))
    attachments_tab = result.find { |item| item[:href] == admin_edition_attachments_path(edition) }

    assert_includes attachments_tab[:label], "Attachments"
    assert_includes attachments_tab[:label], ">2<"
  end
end
