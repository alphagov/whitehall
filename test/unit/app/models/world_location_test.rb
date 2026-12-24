require "test_helper"

class WorldLocationTest < ActiveSupport::TestCase
  should_protect_against_xss_and_content_attacks_on :world_location, :name

  test "should be invalid without a name" do
    world_location = build(:world_location, name: nil)
    assert_not world_location.valid?
  end

  test "should be invalid without a world location type" do
    world_location = build(:world_location, world_location_type: nil)
    assert_not world_location.valid?
  end

  test "should set a slug from the name" do
    world_location = create(:world_location, name: "Costa Rica")
    assert_equal "costa-rica", world_location.slug
  end

  test "should not change the slug when the name is changed" do
    world_location = create(:world_location, name: "New Holland")
    world_location.update!(name: "Australia")
    assert_equal "new-holland", world_location.slug
  end

  test "should not include apostrophes in slug" do
    world_location = create(:world_location, name: "Bob's bike")
    assert_equal "bobs-bike", world_location.slug
  end

  test "should set an analytics identifier on create" do
    world_location = create(:world_location, name: "Costa Rica")
    assert_equal "WL#{world_location.id}", world_location.analytics_identifier
  end

  test "has the correct display type for a world location" do
    world_location = build(:world_location)
    assert_equal "World location", world_location.display_type
  end

  test "has the correct display type for an international delegation" do
    world_location = build(:international_delegation)
    assert_equal "International delegation", world_location.display_type
  end

  test ".worldwide_organisations_with_organisations returns all related organisations" do
    world_location = build_stubbed(:world_location, :with_worldwide_organisations)
    related_organisations = world_location.worldwide_organisations +
      world_location.worldwide_organisations
        .map { |orgs| orgs.organisations.to_a }.flatten

    assert_equal related_organisations, world_location.worldwide_organisations_with_organisations
  end

  test ".published_worldwide_organisations returns all published worldwide organisations" do
    published_wworg_1, published_wworg_2 = create_list(:published_worldwide_organisation, 2)
    world_location = create(:world_location, worldwide_organisations: [published_wworg_1, published_wworg_2, create(:draft_worldwide_organisation)])

    assert_equal [published_wworg_1, published_wworg_2], world_location.published_worldwide_organisations
  end

  test "ordered_by_name sorts by the I18n.default_locale translation for name" do
    world_location1 = create(:world_location, name: "Neverland")
    world_location2 = create(:world_location, name: "Middle Earth")
    world_location3 = create(:world_location, name: "Narnia")

    I18n.with_locale(I18n.default_locale) do
      assert_equal [world_location2, world_location3, world_location1], WorldLocation.ordered_by_name
    end
  end

  test "ordered_by_name uses the I18n.default_locale ordering even if the current locale is not I18n.default_locale" do
    world_location1 = create(:world_location, name: "Neverland")
    world_location2 = create(:world_location, name: "Middle Earth")
    world_location3 = create(:world_location, name: "Narnia")

    I18n.with_locale(:fr) do
      world_location1.name = "Pays imaginaire"
      world_location1.save!
      world_location2.name = "Terre du Milieu"
      world_location2.save!

      assert_equal [world_location2, world_location3, world_location1], WorldLocation.ordered_by_name
    end
  end

  test "we can find those that are countries" do
    world_location = create(:world_location)
    international_delegation = create(:international_delegation)

    countries = WorldLocation.countries
    assert countries.include?(world_location)
    assert_not countries.include?(international_delegation)
  end

  test "we can find those that represent something geographic (if not neccessarily a world location)" do
    world_location = create(:world_location)
    international_delegation = create(:international_delegation)

    geographic = WorldLocation.geographical
    assert geographic.include?(world_location)
    assert_not geographic.include?(international_delegation)
  end

  test "public_path returns the correct path" do
    object = build_stubbed(:world_location, slug: "foo")
    assert_equal "/world/foo", object.public_path
  end

  test "public_path returns the correct path with options" do
    object = build_stubbed(:world_location, slug: "foo")
    assert_equal "/world/foo?cachebust=123", object.public_path(cachebust: "123")
  end

  test "public_url returns the url and appends options" do
    object = build_stubbed(:world_location, slug: "foo")
    assert_equal "https://www.test.gov.uk/world/foo?cachebust=123", object.public_url(cachebust: "123")
  end

  test "republishes embassies and world index pages on creation of world location" do
    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::EmbassiesIndexPresenter)
    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::WorldIndexPresenter)

    Sidekiq::Testing.inline! do
      create(:world_location)
    end
  end

  test "republishes associated Worldwide Organisation pages on update of world location" do
    world_location = create(:world_location, :with_worldwide_organisations)
    world_location.worldwide_organisations.each do |worldwide_organisation|
      PublishingApiDocumentRepublishingJob
        .expects(:perform_async)
        .with(worldwide_organisation.document_id, false)
    end

    Sidekiq::Testing.inline! do
      world_location.update!(name: "new-name")
    end
  end

  test "republishes embassies and world index pages on update of world location" do
    location = create(:world_location)

    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::EmbassiesIndexPresenter)
    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::WorldIndexPresenter)

    Sidekiq::Testing.inline! do
      location.update!(name: "new-name")
    end
  end

  test "republishes embassies and world index pages on deletion of world location" do
    location = create(:world_location)

    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::EmbassiesIndexPresenter)
    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::WorldIndexPresenter)

    Sidekiq::Testing.inline! do
      location.destroy!
    end
  end

  test "publishes to Publishing API when not an international delegation" do
    world_location = build_stubbed(:world_location)
    assert world_location.can_publish_to_publishing_api?
  end

  test "does not publish to Publishing API when an international delegation" do
    world_location = build_stubbed(:international_delegation)
    assert_not world_location.can_publish_to_publishing_api?
  end
end
