require "test_helper"

class ImageTest < ActiveSupport::TestCase
  test "is invalid without any image data" do
    image = build(:image, image_data: nil)
    assert_not image.valid?
    assert_equal "must be present", image.errors[:image_data][0]
  end

  test "#url returns the url from the image data" do
    image = build_stubbed(:image)
    image_data = image.image_data
    image_data.stubs(:file_url).returns("http://example.com/file.jpg")
    assert_equal "http://example.com/file.jpg", image.url
  end

  test "#url accepts similar arguments to file url" do
    data = stub("Image data")
    image = build(:image)
    image.stubs(:image_data).returns(data)
    data.expects(:file_url).with(:s216)
    image.url(:s216)
  end

  test "delegates to image data" do
    image = create(:image)

    assert_equal "minister-of-funk.960x640.jpg", image.filename
    assert_equal "image/jpeg", image.content_type
    assert_equal 960, image.width
    assert_equal 640, image.height
    assert image.bitmap?
    assert_not image.svg?
  end

  test "returns variant url of embed_version if specified in config" do
    image = build(:image)

    image_data = image.image_data

    version = image_data.image_kind_config.versions.first.name

    image_data.image_kind_config.stubs(:embed_version).returns(version)

    assert_equal image.embed_url, image.url(version)
  end

  test "#thumbnail returns variant url of embed_version if specified in config" do
    image = build_stubbed(:image)

    image_data = image.image_data

    version = image_data.image_kind_config.versions.first.name

    image_data.image_kind_config.stubs(:embed_version).returns(version)

    assert_equal image.thumbnail, image.url(version)
  end

  test "returns original url if embed_version not specified in config" do
    image = build(:image)

    image_data = image.image_data

    image_data.image_kind_config.stubs(:embed_version).returns(nil)

    assert_equal image.embed_url, image.url
  end

  test "returns nil for embed_url if not all asset variants are uploaded" do
    image = build_stubbed(:image)

    image_data = image.image_data

    image_data.stubs(:all_asset_variants_uploaded?).returns(false)

    assert_nil image.embed_url
  end

  test "returns live embed URL if the edition is in live state" do
    edition = build_stubbed(:published_fatality_notice)
    image = build(:image, usage: "govspeak_embed", edition: edition)
    image.image_data.stubs(:file_url).returns("https://assets.integration.publishing.service.gov.uk/media/abc123/s960_1.png")
    assert_equal image.embed_url, "https://assets.integration.publishing.service.gov.uk/media/abc123/s960_1.png"
  end

  test "returns draft embed URL if the edition is in draft state" do
    edition = build_stubbed(:draft_fatality_notice)
    image = build(:image, usage: "govspeak_embed", edition: edition)
    image.image_data.stubs(:file_url).returns("https://assets.integration.publishing.service.gov.uk/media/abc123/s960_1.png")
    assert_equal image.embed_url, "https://draft-assets.integration.publishing.service.gov.uk/media/abc123/s960_1.png"
  end

  test "returns false for can_be_lead_image? if not bitmap image" do
    image = build_stubbed(:image, :svg)

    assert_not image.can_be_lead_image?
  end

  test "returns false for can_be_lead_image? if bitmap image that requires crop" do
    image = build_stubbed(:image)
    image_data = image.image_data
    image_data.stubs(:requires_crop?).returns(true)

    assert_not image.can_be_lead_image?
  end

  test "returns true for can_be_lead_image? if bitmap image that does not require crop" do
    image = build_stubbed(:image)
    image_data = image.image_data
    image_data.stubs(:requires_crop?).returns(false)

    assert image.can_be_lead_image?
  end

  test "#can_be_used? returns false if bitmap image requires crop" do
    image = build_stubbed(:image)
    image_data = image.image_data
    image_data.stubs(:requires_crop?).returns(true)

    assert_not image.can_be_used?
  end

  test "#can_be_used? returns true if bitmap image does not require crop" do
    image = build_stubbed(:image)
    image_data = image.image_data
    image_data.stubs(:requires_crop?).returns(false)

    assert image.can_be_used?
  end

  test "#can_be_used? returns true if svg image" do
    image = build_stubbed(:image, :svg)

    assert image.can_be_used?
  end

  test "is invalid if usage nil" do
    image = build(:image, usage: nil, edition: build_stubbed(:draft_fatality_notice))
    assert_not image.valid?
    assert_equal "must be permitted", image.errors[:usage][0]
  end

  test "is invalid if usage is not permitted in edition config" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => "true",
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
            },
          },
        },
      },
    }))
    edition = build_stubbed(:draft_standard_edition, configurable_document_type: "test_type")

    image = build(:image, usage: "not_header", edition:)
    assert_not image.valid?
    assert_equal "must be permitted", image.errors[:usage][0]
  end

  test "#publishing_api_details returns a hash of image details for an SVG" do
    image = build_stubbed(:image, :svg, usage: "header", caption: "An SVG image")

    expected_hash = {
      type: "header",
      caption: "An SVG image",
      content_type: "image/svg+xml",
      sources: {
        s960: image.url,
        s712: image.url,
        s630: image.url,
        s465: image.url,
        s300: image.url,
        s216: image.url,
      },
    }

    assert_equal expected_hash, image.publishing_api_details
  end

  test "#publishing_api_details returns a hash of image details for a bitmap" do
    image = build_stubbed(:image, usage: "header", caption: "A bitmap image")

    expected_hash = {
      type: "header",
      caption: "A bitmap image",
      content_type: "image/jpeg",
      sources: {
        s960: image.url("s960"),
        s712: image.url("s712"),
        s630: image.url("s630"),
        s465: image.url("s465"),
        s300: image.url("s300"),
        s216: image.url("s216"),
      },
    }

    assert_equal expected_hash, image.publishing_api_details
  end

  test "#publishing_api_details omits caption when caption_enabled is false on the image usage" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => true,
          "usages" => {
            "header" => {
              "label" => "header",
              "kinds" => %w[topical_event_header],
              "multiple" => false,
              "caption_enabled" => false,
            },
          },
        },
      },
    }))
    edition = build_stubbed(:draft_standard_edition, configurable_document_type: "test_type")
    image = build_stubbed(:image, :svg, usage: "header", caption: "Should be omitted", edition:)

    expected_hash = {
      type: "header",
      sources: {
        s960: image.url,
        s712: image.url,
        s630: image.url,
        s465: image.url,
        s300: image.url,
        s216: image.url,
      },
      content_type: "image/svg+xml",
    }

    assert_equal expected_hash, image.publishing_api_details
  end

  test "#publishing_api_details includes nil caption when caption_enabled is true on the image usage" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => {
        "images" => {
          "enabled" => true,
          "usages" => {
            "lead" => {
              "label" => "lead",
              "kinds" => %w[default],
              "multiple" => false,
              "caption_enabled" => true,
            },
          },
        },
      },
    }))
    edition = build_stubbed(:draft_standard_edition, configurable_document_type: "test_type")
    image = build_stubbed(:image, usage: "lead", caption: nil, edition:)

    expected_hash = {
      type: "lead",
      caption: nil,
      sources: {
        s960: image.url(:s960),
        s712: image.url(:s712),
        s630: image.url(:s630),
        s465: image.url(:s465),
        s300: image.url(:s300),
        s216: image.url(:s216),
      },
      content_type: "image/jpeg",
    }

    assert_equal expected_hash, image.publishing_api_details
  end

  test "#publishing_api_details uses unprefixed version names as source keys for prefixed image kinds" do
    result = Whitehall::ImageKinds.build_image_kinds(
      "my_prefix" => {
        "display_name" => "Test",
        "valid_width" => 100,
        "valid_height" => 100,
        "version_prefix" => true,
        "allowed_formats" => %w[jpg jpeg gif png svg],
        "versions" => [
          { "name" => "desktop_2x", "width" => 100, "height" => 100 },
          { "name" => "tablet", "width" => 50, "height" => 50, "from_version" => "desktop_2x" },
        ],
      },
    )
    mock_kind = result["my_prefix"]

    image_data = build(:generic_image_data, :svg)
    image_data.stubs(:image_kind_config).returns(mock_kind)
    image_data.stubs(:file_url).returns("http://example.com/image.jpg")
    image = build(:image, image_data:)

    source_keys = image.publishing_api_details[:sources].keys

    assert_includes source_keys, :desktop_2x
    assert_includes source_keys, :tablet
    assert_not(source_keys.any? { |k| k.to_s.start_with?("my_prefix_") })
  end

  test "#deleted? returns true if associated edition has been deleted" do
    image = create(:image, edition: create(:draft_publication))

    image.edition.destroy!

    assert image.reload.deleted?
  end
end
