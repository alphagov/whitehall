require "test_helper"

class EditionLinkTest < ActiveSupport::TestCase
  test "is invalid if the edition already links to the document with the same link type" do
    existing = EditionLink.create!(
      edition: create(:edition),
      document: create(:edition).document,
      link_type: "topical_event",
    )
    duplicate = EditionLink.new(edition: existing.edition, document: existing.document, link_type: "topical_event")

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:document_id], "has already been taken"
  end

  test "is valid if the edition links to the same document with a different link type" do
    existing = EditionLink.create!(
      edition: create(:edition),
      document: create(:edition).document,
      link_type: "topical_event",
    )
    other_type = EditionLink.new(edition: existing.edition, document: existing.document, link_type: "related_guide")

    assert other_type.valid?
  end

  test "the database rejects a duplicate link of the same type from an edition to a document" do
    link = EditionLink.create!(
      edition: create(:edition),
      document: create(:edition).document,
      link_type: "topical_event",
    )

    assert_raises(ActiveRecord::RecordNotUnique) { link.dup.save!(validate: false) }
  end
end
