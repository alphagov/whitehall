require "test_helper"

class FeatureTest < ActiveSupport::TestCase
  test "does not load the legacy topical_event_id column" do
    assert_not_includes Feature.column_names, "topical_event_id"
  end

  test "invalid without document" do
    assert_not build(:feature, document: nil).valid?
  end

  test "invalid without image on create" do
    assert_not build(:feature, image: nil).valid?
  end

  test "invalid if alt text is longer than 255 characters" do
    assert_not build(:feature, alt_text: "a" * 256).valid?
  end

  test "invalid if alt text is entirely made up of spaces and/or quotes" do
    assert_not build(:feature, alt_text: "   '  '  ' ").valid?
    assert_not build(:feature, alt_text: "   \"  \"  \" ").valid?
    assert_not build(:feature, alt_text: "  “” ").valid? # non-ascii quotes
    assert_not build(:feature, alt_text: "  “” “” ").valid? # non-ascii quotes
  end

  test "started_at set by default on creation" do
    feature = Feature.create!(
      image: build(:featured_image_data),
      feature_list: build_stubbed(:feature_list),
      document: build_stubbed(:document),
      alt_text: "foo",
    )

    assert_equal Time.zone.now, feature.started_at
  end

  test ".current lists selects features where ended_at is nil" do
    current = create(:feature, started_at: 2.days.ago, ended_at: nil)
    ended = create(:feature, started_at: 2.days.ago, ended_at: 1.day.ago)
    assert_equal [current], Feature.current
    assert_same_elements [current, ended], Feature.all
  end

  test "#end! sets the ended_at timestamp and saves the model" do
    feature = create(:feature, ended_at: nil)

    assert feature.end!
    assert_equal Time.zone.now, feature.reload.ended_at
  end

  test "#end! sets the ended_at timestamp and saves the model even if it otherwise fails to validate" do
    feature = create(:feature, ended_at: nil)
    feature.started_at = nil

    assert_nothing_raised do
      feature.end!
    end
  end
end
