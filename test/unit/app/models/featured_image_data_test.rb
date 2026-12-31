require "test_helper"

class FeaturedImageDataTest < ActiveSupport::TestCase
  test "rejects SVG logo uploads" do
    svg_image = File.open(Rails.root.join("test/fixtures/images/test-svg.svg"))
    image_data = build(:featured_image_data, file: svg_image)

    assert_not image_data.valid?
    assert_includes image_data.errors.map(&:full_message), "File is of not allowed type \"svg\", allowed types: jpg, jpeg, gif, png"
  end

  test "rejects non-image file uploads" do
    non_image_file = File.open(Rails.root.join("test/fixtures/folders.zip"))
    featuring_image_data = build(:featured_image_data, file: non_image_file)

    assert_not featuring_image_data.valid?
    assert_includes featuring_image_data.errors.map(&:full_message), "File is of not allowed type \"zip\", allowed types: jpg, jpeg, gif, png"
  end

  test "should ensure that file is present" do
    featuring_image_data = build(:featured_image_data, file: nil)

    assert_not featuring_image_data.valid?
    assert_includes featuring_image_data.errors.map(&:full_message), "File cannot be blank"
  end

  test "accepts valid image uploads" do
    jpg_image = File.open(Rails.root.join("test/fixtures/big-cheese.960x640.jpg"))
    featuring_image_data = build(:featured_image_data, file: jpg_image)

    assert featuring_image_data
    assert_empty featuring_image_data.errors
  end

  test "should ensure the image size to be 960x640" do
    image = File.open(Rails.root.join("test/fixtures/images/50x33_gif.gif"))
    featuring_image_data = build(:featured_image_data, file: image)

    assert_not featuring_image_data.valid?
    assert_includes featuring_image_data.errors.map(&:full_message), "File is too small. Select an image that is 960 pixels wide and 640 pixels tall."
  end

  test "should show an error when the image is too large" do
    image = File.open(Rails.root.join("test/fixtures/images/1536x1024_jpeg.jpg"))
    featuring_image_data = build(:featured_image_data, file: image)

    assert_not featuring_image_data.valid?
    assert_includes featuring_image_data.errors.map(&:full_message), "File is too large. Select an image that is 960 pixels wide and 640 pixels tall."
  end

  test "should show an error when the file could not be read" do
    image = File.open(Rails.root.join("test/fixtures/images/not_an_image.jpg"))
    featuring_image_data = build(:featured_image_data, file: image)

    assert_not featuring_image_data.valid?
    assert_includes featuring_image_data.errors.map(&:full_message), "File could not be read. The file may not be an image or may be corrupt."
  end

  test "#all_asset_variants_uploaded? returns true if all assets present" do
    featured_image_data = build(:featured_image_data)

    assert featured_image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns false if an asset variant is missing" do
    featured_image_data = build(:featured_image_data)
    featured_image_data.assets = []

    assert_not featured_image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns true on update if the new assets have finished uploading" do
    featured_image_data = create(:featured_image_data)
    Sidekiq::Job.clear_all

    filename = "big-cheese.960x640.jpg"
    response = { "id" => "http://asset-manager/assets/asset-id", "name" => filename }
    Services.asset_manager.expects(:create_asset).with { |args| args[:file].path =~ /#{filename}/ }.returns(response)
    FeaturedImageUploader.versions.each_key do |version_prefix|
      Services.asset_manager.expects(:create_asset).with { |args| args[:file].path =~ /#{version_prefix}_#{filename}/ }.returns(response)
    end

    featured_image_data.update!(
      featured_image_data.attributes.merge(
        file: upload_fixture(filename),
      ),
    )

    AssetManagerCreateAssetJob.drain

    featured_image_data.reload
    assert featured_image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns false on update if the new assets have not finished uploading" do
    featured_image_data = create(:featured_image_data)

    featured_image_data.update!(
      featured_image_data.attributes.merge(
        file: upload_fixture("big-cheese.960x640.jpg", "image/jpg"),
      ),
    )

    assert_not featured_image_data.all_asset_variants_uploaded?
  end

  test "should not delete previous images when FeaturedImageData is updated" do
    featured_image_data = create(:featured_image_data)

    AssetManagerDeleteAssetJob.expects(:perform_async).never

    featured_image_data.update!(file: upload_fixture("images/960x640_jpeg.jpg"))
  end

  test "should be invalid without a featured_imageable" do
    featured_image_data = build(:featured_image_data, featured_imageable: nil)

    assert_not featured_image_data.valid?
    assert_equal featured_image_data.errors.messages[:featured_imageable], ["cannot be blank"]
  end

  test "#republish_on_assets_ready should republish organisation and associations if assets are ready" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("news_story", { "settings" => { "configurable_document_group" => "news_article" } }))

    organisation = create(:organisation, :with_default_news_image)
    standard_edition = create(:published_standard_edition, configurable_document_type: "news_story", lead_organisations: [organisation])
    create(:draft_standard_edition, configurable_document_type: "news_story", lead_organisations: [organisation], document: standard_edition.document)

    Whitehall::PublishingApi.expects(:republish_async).with(organisation).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(standard_edition.document).once

    organisation.default_news_image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should republish worldwide organisation and associations if assets are ready" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("world_news_story", { "settings" => { "configurable_document_group" => "news_article" } }))

    worldwide_organisation = create(:published_worldwide_organisation, :with_default_news_image)
    worldwide_organisations = [worldwide_organisation]

    published_standard_edition = create(:published_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations:)
    draft_standard_edition = create(:draft_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations:)
    other_organisation_standard_edition = create(:draft_standard_edition, configurable_document_type: "world_news_story", worldwide_organisations: [create(:published_worldwide_organisation, :with_default_news_image)])
    standard_edition_with_image = create(:standard_edition, configurable_document_type: "world_news_story", images: [create(:image)], worldwide_organisations:)

    Whitehall::PublishingApi.expects(:republish_document_async).with(worldwide_organisation.document).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(published_standard_edition.document).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(draft_standard_edition.document).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(other_organisation_standard_edition.document).never
    Whitehall::PublishingApi.expects(:republish_document_async).with(standard_edition_with_image.document).never

    worldwide_organisation.default_news_image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should republish the featurable if assets are ready" do
    organisation = create(:organisation, :with_default_news_image)

    Whitehall::PublishingApi.expects(:republish_async).with(organisation).once

    organisation.default_news_image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should republish person and associations if assets are ready" do
    person = create(:person, :with_image)
    speech = create(:published_speech, role_appointment: create(:role_appointment, role: create(:ministerial_role), person:))
    create(:draft_speech, role_appointment: create(:role_appointment, role: create(:ministerial_role), person:), document: speech.document)
    create(:historical_account, person:)

    Whitehall::PublishingApi.expects(:republish_async).with(person).once
    Whitehall::PublishingApi.expects(:republish_async).with(person.historical_account).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(speech.document).once

    person.image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should republish feature via organisation if assets are ready" do
    speech1 = build_stubbed(:speech)
    speech2 = build_stubbed(:speech)
    document = build_stubbed(:document, editions: [speech1, speech2])

    organisation = build_stubbed(:organisation)
    feature_list = build_stubbed(:feature_list, featurable: organisation, locale: :en)
    feature = build_stubbed(:feature, document:, feature_list:)
    featurable = feature.feature_list.featurable

    Whitehall::PublishingApi.expects(:republish_async).with(featurable).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(document).once

    feature.image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should republish feature via world location news if assets are ready" do
    speech1 = create(:speech)
    speech2 = create(:speech)
    document = create(:document, editions: [speech1, speech2])

    world_location = create(:world_location)
    world_location_news = world_location.world_location_news
    feature_list = create(:feature_list, featurable: world_location_news, locale: :en)
    feature = create(:feature, document:, feature_list:)
    featurable = feature.feature_list.featurable

    Whitehall::PublishingApi.expects(:republish_async).with(featurable).once
    Whitehall::PublishingApi.expects(:republish_document_async).with(document).once

    feature.image.republish_on_assets_ready
  end

  test "#republish_on_assets_ready should not run any republishing action if assets are not ready" do
    person = build_stubbed(:person, :with_image)
    person.image.assets.destroy_all
    speech = build_stubbed(:speech, role_appointment: build_stubbed(:role_appointment, role: build_stubbed(:ministerial_role), person:))
    build_stubbed(:historical_account, person:)

    Whitehall::PublishingApi.expects(:republish_async).with(person).never
    Whitehall::PublishingApi.expects(:republish_async).with(person.historical_account).never
    Whitehall::PublishingApi.expects(:republish_document_async).with(speech.document).never

    person.image.republish_on_assets_ready
  end

  test "#publishing_api_payload returns image sources and content type" do
    featured_image_data = build_stubbed(:featured_image_data)

    expected_payload = {
      sources: {
        s960: featured_image_data.url("s960"),
        s712: featured_image_data.url("s712"),
        s630: featured_image_data.url("s630"),
        s465: featured_image_data.url("s465"),
        s300: featured_image_data.url("s300"),
        s216: featured_image_data.url("s216"),
      },
      content_type: featured_image_data.content_type,
    }

    assert_equal expected_payload, featured_image_data.publishing_api_details
  end
end
