require "test_helper"

class EditionLinkTest < ActiveSupport::TestCase
  test "the database rejects a duplicate link of the same type from an edition to a document" do
    link = EditionLink.create!(
      edition: create(:edition),
      document: create(:edition).document,
      link_type: "topical_event",
    )

    assert_raises(ActiveRecord::RecordNotUnique) { link.dup.save!(validate: false) }
  end
end
