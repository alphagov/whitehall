require "test_helper"

class ImageProcessingDefaultTest < ActiveSupport::TestCase
  test "ImageUploader does not resize versions by default, as each shells out to ImageMagick" do
    assert_not ImageUploader.enable_processing
  end

  test "FeaturedImageUploader does not resize versions by default, as each shells out to ImageMagick" do
    assert_not FeaturedImageUploader.enable_processing
  end
end
