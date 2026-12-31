require "test_helper"

class WorldwideOrganisationTest < ActiveSupport::TestCase
  test "can be associated with one or more worldwide offices" do
    worldwide_organisation = create(:worldwide_organisation)
    worldwide_office = create(:worldwide_office, edition: worldwide_organisation)

    assert_equal [worldwide_office], worldwide_organisation.offices
  end

  test "can have a default news article image" do
    image = build(:featured_image_data)
    worldwide_organisation = build(:worldwide_organisation, default_news_image: image)
    assert_equal image, worldwide_organisation.default_news_image
  end

  test "republishes standard editions in the news articles group, after commit, to ensure update of the default news image" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("world_news_story", { "settings" => { "configurable_document_group" => "news_article" } }))

    worldwide_organisation = create(:published_worldwide_organisation, :with_default_news_image)
    worldwide_organisations = [worldwide_organisation]

    published_standard_edition = create(:published_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations:)
    draft_standard_edition = create(:draft_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations:)
    other_organisation_standard_edition = create(:draft_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations: [create(:published_worldwide_organisation, :with_default_news_image)])
    standard_edition_with_image = create(:standard_edition, configurable_document_type: "world_news_story", images: [create(:image)], worldwide_organisations:)

    Whitehall::PublishingApi.expects(:republish_document_async).with(published_standard_edition.document).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(draft_standard_edition.document).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(other_organisation_standard_edition.document).never
    Whitehall::PublishingApi.expects(:republish_document_async).with(standard_edition_with_image.document).never

    worldwide_organisation.create_draft(create(:writer))
  end

  %w[published superseded withdrawn unpublished].each do |post_publication_state|
    test "republishes embassies index page when the worldwide organisation is #{post_publication_state}" do
      worldwide_organisation = create(:draft_worldwide_organisation)

      PresentPageToPublishingApiJob.expects(:perform_async).with("PublishingApi::EmbassiesIndexPresenter").once

      worldwide_organisation.update!(state: post_publication_state)
    end
  end

  test "does not republish the embassies index page when editing a draft" do
    worldwide_organisation = create(:draft_worldwide_organisation)

    PresentPageToPublishingApiJob.expects(:perform_async).with("PublishingApi::EmbassiesIndexPresenter").never

    worldwide_organisation.update!(title: "New title")
  end

  test "destroys associated worldwide offices" do
    worldwide_organisation = create(:worldwide_organisation)
    worldwide_office = create(:worldwide_office)
    worldwide_organisation.offices << worldwide_office

    worldwide_organisation.destroy!

    assert_equal 0, worldwide_organisation.offices.count
  end

  test "should be be valid without taxons" do
    worldwide_organisation = build(:draft_worldwide_organisation)
    assert worldwide_organisation.valid?
  end

  test "should set an analytics identifier on create" do
    worldwide_organisation = create(:worldwide_organisation)
    assert_equal "WO#{worldwide_organisation.id}", worldwide_organisation.analytics_identifier
  end

  test "an ambassadorial role is a primary role and not a secondary one" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_nil worldwide_organisation.primary_role

    ambassador_role = create(:ambassador_role, :occupied)
    worldwide_organisation.roles << ambassador_role

    assert_equal ambassador_role, worldwide_organisation.primary_role
    assert_nil worldwide_organisation.secondary_role
  end

  test "a high commissioner role is a primary role and not a secondary one" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_nil worldwide_organisation.primary_role

    high_commissioner_role = create(:high_commissioner_role, :occupied)
    worldwide_organisation.roles << high_commissioner_role

    assert_equal high_commissioner_role, worldwide_organisation.primary_role
    assert_nil worldwide_organisation.secondary_role
  end

  test "a governor role is a primary role and not a secondary one" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_nil worldwide_organisation.primary_role

    governor_role = create(:governor_role, :occupied)
    worldwide_organisation.roles << governor_role

    assert_equal governor_role, worldwide_organisation.primary_role
    assert_nil worldwide_organisation.secondary_role
  end

  test "a deputy head of mission is second in charge and not a primary one" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_nil worldwide_organisation.secondary_role

    deputy_role = create(:deputy_head_of_mission_role, :occupied)
    worldwide_organisation.roles << deputy_role

    assert_equal deputy_role, worldwide_organisation.secondary_role
    assert_nil worldwide_organisation.primary_role
  end

  test "office_staff_roles returns worldwide office staff roles" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_equal [], worldwide_organisation.office_staff_roles

    staff_role1 = create(:worldwide_office_staff_role, :occupied)
    staff_role2 = create(:worldwide_office_staff_role, :occupied)
    worldwide_organisation.roles << staff_role1
    worldwide_organisation.roles << staff_role2

    assert_equal [staff_role1, staff_role2], worldwide_organisation.office_staff_roles
    assert_nil worldwide_organisation.primary_role
    assert_nil worldwide_organisation.secondary_role
  end

  test "primary_roles returns all primary roles" do
    worldwide_organisation = create(:worldwide_organisation)
    assert_equal [], worldwide_organisation.primary_roles

    ambassador_role1 = create(:ambassador_role, :occupied)
    high_commissioner_role = create(:high_commissioner_role, :occupied)
    governor_role = create(:governor_role, :occupied)
    ambassador_role2 = create(:ambassador_role, :occupied)

    worldwide_organisation.roles << ambassador_role1
    worldwide_organisation.roles << high_commissioner_role
    worldwide_organisation.roles << governor_role
    worldwide_organisation.roles << ambassador_role2

    assert_equal [ambassador_role1, high_commissioner_role, governor_role, ambassador_role2], worldwide_organisation.primary_roles
    assert_equal [], worldwide_organisation.secondary_roles
    assert_equal [], worldwide_organisation.office_staff_roles
  end

  test "secondary_roles returns all secondary roles" do
    worldwide_organisation = create(:worldwide_organisation)
    assert_equal [], worldwide_organisation.secondary_roles

    deputy_role1 = create(:deputy_head_of_mission_role, :occupied)
    deputy_role2 = create(:deputy_head_of_mission_role, :occupied)

    worldwide_organisation.roles << deputy_role1
    worldwide_organisation.roles << deputy_role2

    assert_equal [deputy_role1, deputy_role2], worldwide_organisation.secondary_roles
    assert_equal [], worldwide_organisation.primary_roles
    assert_equal [], worldwide_organisation.office_staff_roles
  end

  test "primary, secondary and office staff roles return occupied roles only" do
    worldwide_organisation = create(:worldwide_organisation)

    worldwide_organisation.roles << create(:ambassador_role, :vacant)
    worldwide_organisation.roles << create(:deputy_head_of_mission_role, :vacant)
    worldwide_organisation.roles << create(:worldwide_office_staff_role, :vacant)

    assert_nil worldwide_organisation.primary_role
    assert_nil worldwide_organisation.secondary_role
    assert_equal [], worldwide_organisation.office_staff_roles

    a = create(:ambassador_role, :occupied)
    b = create(:deputy_head_of_mission_role, :occupied)
    c = create(:worldwide_office_staff_role, :occupied)
    worldwide_organisation.roles << a
    worldwide_organisation.roles << b
    worldwide_organisation.roles << c

    assert_equal a, worldwide_organisation.primary_role
    assert_equal b, worldwide_organisation.secondary_role
    assert_equal [c], worldwide_organisation.office_staff_roles
  end

  test "should clone social media associations which don't have translations when new draft of published edition is created" do
    published_worldwide_organisation = create(
      :worldwide_organisation,
      :published,
      :with_social_media_account,
    )
    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    draft_worldwide_organisation.reload

    assert_equal published_worldwide_organisation.social_media_accounts.first.title, draft_worldwide_organisation.social_media_accounts.first.title
    assert_equal published_worldwide_organisation.social_media_accounts.first.url, draft_worldwide_organisation.social_media_accounts.first.url
  end

  test "should clone social media associations and their translations when new draft of published edition is created" do
    published_worldwide_organisation = create(
      :worldwide_organisation,
      :published,
      :with_social_media_account,
      translated_into: [:cy],
    )

    I18n.with_locale(:cy) do
      published_worldwide_organisation.social_media_accounts.first.update!(
        title: "Title in Welsh",
        url: "https://www.gov.cymru",
      )
    end

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    draft_worldwide_organisation.reload

    assert_equal published_worldwide_organisation.social_media_accounts.first.title, draft_worldwide_organisation.social_media_accounts.first.title
    assert_equal published_worldwide_organisation.social_media_accounts.first.url, draft_worldwide_organisation.social_media_accounts.first.url

    I18n.with_locale(:cy) do
      assert_equal "Title in Welsh", draft_worldwide_organisation.social_media_accounts.first.title
      assert_equal "https://www.gov.cymru", draft_worldwide_organisation.social_media_accounts.first.url
    end
  end

  test "should clone social media accounts with over-long URLs when new draft of published edition is created" do
    published_worldwide_organisation = create(
      :worldwide_organisation,
      :published,
      :with_social_media_account,
    )
    long_url = "https://www.example.com/#{'a' * 260}"
    published_worldwide_organisation.social_media_accounts.first.tap do |account|
      account.url = long_url
      account.save!(validate: false)
    end

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    assert_equal long_url, draft_worldwide_organisation.reload.social_media_accounts.first.url
  end

  test "should clone translations of social media accounts with over-long URLs when new draft of published edition is created" do
    published_worldwide_organisation = create(
      :worldwide_organisation,
      :published,
      :with_social_media_account,
      translated_into: [:cy],
    )
    long_url = "https://www.example.com/#{'a' * 260}"
    I18n.with_locale(:cy) do
      published_worldwide_organisation.social_media_accounts.first.tap do |account|
        account.title = "Title in Welsh"
        account.url = long_url
        account.save!(validate: false)
      end
    end

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    I18n.with_locale(:cy) do
      assert_equal long_url, draft_worldwide_organisation.reload.social_media_accounts.first.url
    end
  end

  test "should clone office and contact associations when new draft of published edition is created" do
    contact = create(:contact, translated_into: [:es])
    create(:contact_number, translated_into: [:es], contact:)
    published_worldwide_organisation = create(:worldwide_organisation, :published, translated_into: [:es])
    office = create(
      :worldwide_office,
      edition: published_worldwide_organisation,
      contact:,
      services: [create(:worldwide_service)],
    )
    published_worldwide_organisation.main_office = office
    published_worldwide_organisation.save!(validate: false)

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))
    published_worldwide_organisation.reload

    assert_equal published_worldwide_organisation.offices.first.attributes.except("id", "edition_id"),
                 draft_worldwide_organisation.offices.first.attributes.except("id", "edition_id")

    assert_equal published_worldwide_organisation.offices.first.contact.attributes.except("id", "contactable_id"),
                 draft_worldwide_organisation.offices.first.contact.attributes.except("id", "contactable_id")

    assert_equal published_worldwide_organisation.offices.first.services,
                 draft_worldwide_organisation.offices.first.services

    assert_equal published_worldwide_organisation.offices.first.contact.contact_numbers.first.attributes.except("id", "contact_id"),
                 draft_worldwide_organisation.offices.first.contact.contact_numbers.first.attributes.except("id", "contact_id")

    assert_equal published_worldwide_organisation.offices.first.contact.contact_numbers.first.translations.find_by(locale: :es).attributes.except("id", "contact_number_id", "contact_id"),
                 draft_worldwide_organisation.offices.first.contact.contact_numbers.first.translations.find_by(locale: :es).attributes.except("id", "contact_number_id", "contact_id")

    assert_equal published_worldwide_organisation.main_office.attributes.except("id", "edition_id"),
                 draft_worldwide_organisation.main_office.attributes.except("id", "edition_id")

    assert_equal published_worldwide_organisation.offices.first.contact.translations.find_by(locale: :es).attributes.except("id", "contact_id"),
                 draft_worldwide_organisation.offices.first.contact.translations.find_by(locale: :es).attributes.except("id", "contact_id")

    assert_equal published_worldwide_organisation.offices.first.contact.translations.find_by(locale: :en).attributes.except("id", "contact_id"),
                 draft_worldwide_organisation.offices.first.contact.translations.find_by(locale: :en).attributes.except("id", "contact_id")

    assert published_worldwide_organisation.main_office != draft_worldwide_organisation.main_office
    assert_equal published_worldwide_organisation.main_office.attributes.except("id", "edition_id"),
                 draft_worldwide_organisation.main_office.attributes.except("id", "edition_id")
  end

  test "should clone offices whose contact is invalid when new draft of published edition is created" do
    published_worldwide_organisation = create(:worldwide_organisation, :published)
    office = create(:worldwide_office, edition: published_worldwide_organisation)
    office.contact.street_address = nil
    office.contact.save!(validate: false)

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    draft_contact = draft_worldwide_organisation.reload.offices.first.contact
    assert_equal office.contact.title, draft_contact.title
    assert_nil draft_contact.street_address
  end

  test "should retain home page lists for offices when new draft of published edition is created" do
    published_worldwide_organisation = create(:worldwide_organisation, :published, :with_main_office, :with_home_page_offices)

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))
    published_worldwide_organisation.reload

    assert_equal published_worldwide_organisation.home_page_offices.first.attributes.except("id", "edition_id"),
                 draft_worldwide_organisation.home_page_offices.first.attributes.except("id", "edition_id")
  end

  test "should clone default news image when new draft of published edition is created" do
    published_worldwide_organisation = create(
      :worldwide_organisation,
      :published,
      :with_default_news_image,
    )

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    assert_equal published_worldwide_organisation.default_news_image.attributes.except("id", "featured_imageable_id"), draft_worldwide_organisation.default_news_image.attributes.except("id", "featured_imageable_id")
    published_worldwide_organisation.default_news_image.assets.each_with_index do |asset, index|
      assert_equal asset.attributes.except("id", "assetable_id"), draft_worldwide_organisation.default_news_image.assets[index].attributes.except("id", "assetable_id")
    end
  end

  test "should clone pages when a new draft of published edition is created" do
    published_worldwide_organisation = create(:worldwide_organisation, :published, translated_into: [:fr])
    create(:worldwide_organisation_page, edition: published_worldwide_organisation, translated_into: [:fr])

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    assert_equal published_worldwide_organisation.reload.pages.first.attributes.except("id", "edition_id"), draft_worldwide_organisation.pages.first.attributes.except("id", "edition_id")
    assert_equal published_worldwide_organisation.pages.first.translations.find_by(locale: :fr).attributes.except("id", "worldwide_organisation_page_id"),
                 draft_worldwide_organisation.pages.first.translations.find_by(locale: :fr).attributes.except("id", "worldwide_organisation_page_id")
    assert_equal published_worldwide_organisation.pages.first.translations.find_by(locale: :en).attributes.except("id", "worldwide_organisation_page_id"),
                 draft_worldwide_organisation.pages.first.translations.find_by(locale: :en).attributes.except("id", "worldwide_organisation_page_id")
  end

  test "should clone page attachments when a new draft of published edition is created" do
    page = create(:worldwide_organisation_page)
    attachment = build(:file_attachment)
    page.attachments << attachment
    published_worldwide_organisation = create(:worldwide_organisation, :published, pages: [page])

    draft_worldwide_organisation = published_worldwide_organisation.create_draft(create(:writer))

    cloned_attachment = draft_worldwide_organisation.pages.first.attachments.first
    assert_equal cloned_attachment.attributes.except("id", "attachable_id", "safely_resluggable"), attachment.attributes.except("id", "attachable_id", "safely_resluggable")
  end

  test "when destroyed, will remove its home page list for storing offices" do
    worldwide_organisation = create(:worldwide_organisation)
    h = worldwide_organisation.__send__(:home_page_offices_list)
    worldwide_organisation.destroy!
    assert_not HomePageList.exists?(h.id)
  end

  test "has an overridable default main office" do
    worldwide_organisation = create(:worldwide_organisation)

    assert_nil worldwide_organisation.main_office

    office1 = create(:worldwide_office, edition: worldwide_organisation)
    assert_equal office1, worldwide_organisation.main_office

    office2 = create(:worldwide_office, edition: worldwide_organisation)
    worldwide_organisation.offices << office2
    assert_equal office1, worldwide_organisation.main_office

    worldwide_organisation.main_office = office2
    assert_equal office2, worldwide_organisation.main_office
  end

  test "distinguishes between the main office and other offices" do
    offices = [build(:worldwide_office), build(:worldwide_office)]
    worldwide_organisation = build(:worldwide_organisation, offices:, main_office: offices.last)

    assert worldwide_organisation.is_main_office?(offices.last)
    assert_not worldwide_organisation.is_main_office?(offices.first)
  end

  test "can list other offices" do
    offices = [build(:worldwide_office), build(:worldwide_office)]

    assert_equal [], build(:worldwide_organisation, offices: []).other_offices
    assert_equal [], build(:worldwide_organisation, offices: offices.take(1)).other_offices
    assert_equal [offices.last], build(:worldwide_organisation, offices:, main_office: offices.first).other_offices
  end

  test "knows if a given office is on its home page" do
    worldwide_organisation = build(:worldwide_organisation)
    office = build(:worldwide_office)
    h = build(:home_page_list)
    HomePageList.stubs(:get).returns(h)
    h.expects(:shown_on_home_page?).with(office).returns :the_answer

    assert_equal :the_answer, worldwide_organisation.office_shown_on_home_page?(office)
  end

  test "knows that the main office is on the home page, even if it's not explicitly in the list" do
    worldwide_organisation = create(:worldwide_organisation)
    office1 = create(:worldwide_office, edition: worldwide_organisation)
    office2 = create(:worldwide_office, edition: worldwide_organisation)
    worldwide_organisation.add_office_to_home_page!(office1)
    worldwide_organisation.main_office = office2

    assert worldwide_organisation.office_shown_on_home_page?(office2)
  end

  test "has a list of offices that are on its home page" do
    worldwide_organisation = build(:worldwide_organisation)
    h = build(:home_page_list)
    HomePageList.stubs(:get).returns(h)
    h.expects(:items).returns [:the_list_of_offices]

    assert_equal [:the_list_of_offices], worldwide_organisation.home_page_offices
  end

  test "the list of offices that are on its home page excludes the main office" do
    worldwide_organisation = create(:worldwide_organisation)
    office1 = create(:worldwide_office, edition: worldwide_organisation)
    office2 = create(:worldwide_office, edition: worldwide_organisation)
    office3 = create(:worldwide_office, edition: worldwide_organisation)
    worldwide_organisation.add_office_to_home_page!(office1)
    worldwide_organisation.add_office_to_home_page!(office2)
    worldwide_organisation.add_office_to_home_page!(office3)
    worldwide_organisation.main_office = office2

    assert_equal [office1, office3], worldwide_organisation.home_page_offices
  end

  test "can add a office to the list of those that are on its home page" do
    worldwide_organisation = build(:worldwide_organisation)
    office = build(:worldwide_office)
    h = build(:home_page_list)
    HomePageList.stubs(:get).returns(h)
    h.expects(:add_item).with(office).returns :a_result

    assert_equal :a_result, worldwide_organisation.add_office_to_home_page!(office)
  end

  test "can remove a office from the list of those that are on its home page" do
    worldwide_organisation = build(:worldwide_organisation)
    office = build(:worldwide_office)
    h = build(:home_page_list)
    HomePageList.stubs(:get).returns(h)
    h.expects(:remove_item).with(office).returns :a_result

    assert_equal :a_result, worldwide_organisation.remove_office_from_home_page!(office)
  end

  test "can reorder the contacts on the list" do
    worldwide_organisation = build(:worldwide_organisation)
    office1 = build(:worldwide_office)
    office2 = build(:worldwide_office)
    h = build(:home_page_list)
    HomePageList.stubs(:get).returns(h)
    h.expects(:reorder_items!).with([office1, office2]).returns :a_result

    assert_equal :a_result, worldwide_organisation.reorder_offices_on_home_page!([office1, office2])
  end

  test "maintains a home page list for storing offices" do
    worldwide_organisation = build(:worldwide_organisation)
    HomePageList.expects(:get).with(has_entries(owned_by: worldwide_organisation, called: "offices")).returns :a_home_page_list_of_offices
    assert_equal :a_home_page_list_of_offices, worldwide_organisation.__send__(:home_page_offices_list)
  end

  test "#corporate_information_page_types does not return `About us` pages" do
    organisation = build(:worldwide_organisation)

    assert_not_includes organisation.corporate_information_page_types.map(&:slug), "about"
    assert_not_includes organisation.corporate_information_page_types.map(&:id), 20
  end

  test "should be valid without world locations" do
    organisation = build(:worldwide_organisation)
    organisation.world_locations = []
    assert organisation.valid?
  end

  %w[body summary title].each do |param|
    test "should not be valid without a #{param}" do
      assert_not build(:worldwide_organisation, param.to_sym => nil).valid?
    end
  end
end
