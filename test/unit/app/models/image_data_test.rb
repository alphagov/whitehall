require "test_helper"

class ImageDataTest < ActiveSupport::TestCase
  include ActionDispatch::TestProcess

  test "should be invalid without a file and show only the valid image types for the image kind" do
    image_data = build(:image_data, file: nil, image_kind: "topical_event_header")
    assert_not image_data.valid?
    assert image_data.errors[:file].present?

    assert_includes image_data.errors[:file],
                    "not provided. Images can be JPG, JPEG, GIF or PNG files."
  end

  test "should raise validation error if not of expected type" do
    image_data = build(:image_data, file: File.open(Rails.root.join("test/fixtures/empty_file.txt")))

    assert_not image_data.valid?
    assert image_data.errors.of_kind?(:file, :carrierwave_integrity_error)
    assert(image_data.errors[:file].any? { |msg| msg == "is of not allowed type \"txt\", allowed types: jpg, jpeg, gif, png, svg" })
  end

  test "should raise validation error with custom allowed types allowlist dependent on image kind" do
    image_data = build(:image_data, image_kind: "topical_event_header", file: File.open(Rails.root.join("test/fixtures/empty_file.txt")))

    assert_not image_data.valid?
    assert image_data.errors.of_kind?(:file, :carrierwave_integrity_error)
    assert(image_data.errors[:file].any? { |msg| msg == "is of not allowed type \"txt\", allowed types: jpg, jpeg, gif, png" },
           "Expected error to show all image types except SVG, got: #{image_data.errors[:file]}")
  end

  test "should raise exception when the file attribute is set without an image kind" do
    assert_raises ImageKind::MissingKindError do
      build(:image_data, image_kind: nil)
    end
  end

  test "returns unique auth_bypass_ids from its image's editions" do
    fatality_notice_1 = build_stubbed(:fatality_notice, :with_auth_bypass_id)
    fatality_notice_2 = build_stubbed(:fatality_notice, :with_auth_bypass_id)
    images_from_first_edition = (1..3).map { |i| build(:image, id: i, edition: fatality_notice_1) }
    images_from_second_edition = (4..6).map { |i| build(:image, id: i, edition: fatality_notice_2) }

    image_data = build_stubbed(:image_data, images: images_from_first_edition + images_from_second_edition)

    assert_equal [fatality_notice_1.auth_bypass_id, fatality_notice_2.auth_bypass_id], image_data.auth_bypass_ids
  end

  test "excludes editions that have no auth_bypass_id" do
    edition_with_token = build_stubbed(:fatality_notice, :with_auth_bypass_id)
    edition_without_token = build_stubbed(:fatality_notice)
    edition_without_token.auth_bypass_id = nil
    images = [
      build(:image, id: 1, edition: edition_with_token),
      build(:image, id: 2, edition: edition_without_token),
    ]

    image_data = build_stubbed(:image_data, images:)

    assert_equal [edition_with_token.auth_bypass_id], image_data.auth_bypass_ids
  end

  test "rejects images smaller than 960x640 with filename in error" do
    image_data = build_example("50x33_gif.gif")
    assert_not image_data.valid?
    assert image_data.errors.of_kind?(:file, :carrierwave_integrity_error)
    assert image_data.errors[:file].any? { |msg| msg.start_with?("\"50x33_gif.gif\"") },
           "Expected error to include filename, got: #{image_data.errors[:file]}"
  end

  test "does not show redundant presence error when CarrierWave integrity error exists" do
    image_data = build_example("50x33_gif.gif")
    assert_not image_data.valid?
    assert_not image_data.errors[:file].any? { |msg| msg.include?("cannot be uploaded") },
               "Expected presence error to be suppressed when integrity error exists, got: #{image_data.errors[:file]}"
  end

  test "accepts images with 960x640 dimensions" do
    image_data = build_example("960x640_jpeg.jpg")
    assert image_data.valid?
  end

  test "returns image dimensions if saved image bitmap" do
    image_data = build_example("960x960_jpeg.jpg")
    image_data.save!
    assert image_data.height, 960
    assert image_data.width, 960
  end

  test "returns no image dimensions if saved image not bitmap" do
    svg = upload_fixture("images/test-svg.svg", "image/svg+xml")
    image_data = ImageData.create!(image_kind: "default", file: svg)
    assert_nil image_data.height
    assert_nil image_data.width
  end

  test "rejects image as 'too small' when it's too large in one dimension but too small in another, with filename in error" do
    image_data = build_example("300x1000_png.png")
    assert_not image_data.valid?
    assert image_data.errors.of_kind?(:file, :carrierwave_integrity_error)
    assert image_data.errors[:file].any? { |msg| msg.start_with?("\"300x1000_png.png\"") },
           "Expected error to include filename, got: #{image_data.errors[:file]}"
  end

  test "rejects images with duplicate filename on edition" do
    image_data = build_example("960x640_jpeg.jpg")
    edition = create(:fatality_notice, images: [build(:image, image_data:)])
    image = build(:image, image_data:, edition:)

    image_data.validate_on_image = image

    assert_not image_data.valid?
    assert_equal ["\"960x640_jpeg.jpg\" is not unique. All your file names must be different. Do not use special characters to create another version of the same file name."], image_data.errors[:file]
  end

  test "does not validate unique filename if validate_on_image is not assigned" do
    image_data = build_example("960x640_jpeg.jpg")
    edition = build_stubbed(:fatality_notice, images: [build(:image, image_data:)])
    build(:image, image_data:, edition:)

    assert image_data.valid?
  end

  test ".attachable returns edition of last image in images" do
    image_data = build_example("960x640_jpeg.jpg")
    edition = build_stubbed(:fatality_notice, images: [build(:image, image_data:)])
    build(:image, image_data:, edition:)

    assert image_data.attachable, edition
  end

  test ".attachable returns new Edition if no images" do
    image_data = build(:image_data)

    assert image_data.attachable.is_a?(Edition)
    assert image_data.attachable.new_record?
  end

  test ".attachments returns list of images" do
    image_data = build_example("960x640_jpeg.jpg")
    edition = build_stubbed(:fatality_notice, images: [build(:image, image_data:)])
    image = build(:image, image_data:, edition:)

    assert image_data.attachments, [image]
  end

  test "#bitmap? is false for SVG files" do
    assert_not build_example("test-svg.svg").bitmap?
  end

  test "#bitmap? is true for non-SVG files" do
    assert build_example("50x33_gif.gif").bitmap?
    assert build_example("300x1000_png.png").bitmap?
    assert build_example("960x640_jpeg.jpg").bitmap?
  end

  test "should not delete assets when ImageData gets deleted" do
    image_data = create(:image_data)
    assert_equal 7, image_data.assets.count

    image_data.destroy!
    assert_equal 7, image_data.assets.count
  end

  test "#all_asset_variants_uploaded? returns true if all assets present" do
    image_data = build(:image_data)

    assert image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns true if original asset present for svg" do
    image_data = build(:image_data_for_svg)

    assert image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns false if some assets are missing" do
    image_data = build(:image_data_with_no_assets)
    image_data.assets = [build(:asset), build(:asset, variant: Asset.variants[:s960])]

    assert_not image_data.all_asset_variants_uploaded?
  end

  test "#all_asset_variants_uploaded? returns false if there are no assets" do
    image_data = build(:image_data_with_no_assets)

    assert_not image_data.all_asset_variants_uploaded?
  end

  test ".svg? returns true when the carrierwave image filename ends with .svg" do
    image_data = build(:image_data, file: File.open(Rails.root.join("test/fixtures/images/test-svg.svg")))

    assert image_data.svg?
  end

  test ".svg? returns true when the carrierwave image filename does not end with .svg" do
    image_data = build(:image_data)

    assert_not image_data.svg?
  end

  def build_example(file_name)
    file = File.open(Rails.root.join("test/fixtures/images", file_name))
    build(:image_data, file:)
  end
end
