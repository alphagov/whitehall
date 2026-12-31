require "test_helper"

class StandardEdition::ChildDocumentTest < ActiveSupport::TestCase
  extend Minitest::Spec::DSL

  test "parent_relationship returns ParentChildRelationship object" do
    test_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    create(
      :parent_child_relationship,
      parent_edition: parent_edition,
      child_document: child_edition.document,
    )

    assert child_edition.reload.parent_relationship.is_a?(ParentChildRelationship)
  end

  test "parent_edition returns Edition object" do
    test_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    create(
      :parent_child_relationship,
      parent_edition: parent_edition,
      child_document: child_edition.document,
    )

    assert_equal child_edition.reload.parent_edition, parent_edition
  end

  test "parent_edition_id returns the ID of the parent edition" do
    test_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    create(
      :parent_child_relationship,
      parent_edition: parent_edition,
      child_document: child_edition.document,
    )

    assert_equal child_edition.reload.parent_edition_id, parent_edition.id
  end

  test "parent_edition_must_exist validation works correctly" do
    test_type = build_configurable_document_type("test_type")
    ConfigurableDocumentType.setup_test_types(test_type)

    child_edition = build(:standard_edition, configurable_document_type: "test_type")
    child_edition.build_parent_relationship(parent_edition_id: 9999) # Non-existent parent edition

    assert_not child_edition.valid?
    assert_includes child_edition.errors[:parent_edition_id], "A child page must have a parent page"
  end

  test "validates parent_relationship is valid" do
    test_type = build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [
          {
            "document_type" => "test_type",
          },
        ],
      },
    })

    ConfigurableDocumentType.setup_test_types(test_type)

    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition.build_parent_relationship(child_document: child_edition.document)

    assert_not child_edition.valid?
    assert_includes child_edition.errors[:parent_edition_id], "cannot be blank"
  end

  test "has no unmet publishing prerequisites when it has no parent" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    edition = create(:draft_standard_edition, configurable_document_type: "test_type")

    assert edition.parent_publication_requirement_met?
    assert_empty edition.unmet_publishing_prerequisites
  end

  test "has no unmet publishing prerequisites when its parent has been published" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    parent_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition:, child_document: child_edition.document)

    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    child_edition.reload

    assert child_edition.parent_publication_requirement_met?
    assert_empty child_edition.unmet_publishing_prerequisites
    child_edition.valid?(:publish)
    assert_empty child_edition.errors[:base]
  end

  test "cannot be published if the parent has been withdrawn" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    parent_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition:, child_document: child_edition.document)
    parent_edition.update!(state: "withdrawn")
    child_edition.reload

    message = "You need to unwithdraw the test type page before you can publish this child page."

    assert_equal [message], child_edition.unmet_publishing_prerequisites
    assert_not child_edition.valid?(:publish)
    assert_includes child_edition.errors[:base], message
  end

  test "cannot be published if the parent has been withdrawn, even if a newer draft has been made" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    parent_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition: parent_edition, child_document: child_edition.document)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    # create a new draft of the parent, including relationships
    parent_edition.create_draft(parent_edition.creator)
    parent_edition.update!(state: "withdrawn")

    child_edition.reload
    message = "You need to unwithdraw the test type page before you can publish this child page."

    assert_equal [message], child_edition.unmet_publishing_prerequisites
    assert_not child_edition.valid?(:publish)
    assert_includes child_edition.errors[:base], message
  end

  test "cannot be published until its parent has been published" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    parent_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition:, child_document: child_edition.document)
    child_edition.reload
    message = "You need to publish the test type page before you can publish this child page."

    assert_not child_edition.parent_publication_requirement_met?
    assert_equal [message], child_edition.unmet_publishing_prerequisites
    assert_not child_edition.valid?(:publish)
    assert_includes child_edition.errors[:base], message
  end

  test "cannot be published if its parent is in a pre-published state" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))

    Edition::PRE_PUBLICATION_STATES.each do |state|
      parent_edition = create("#{state}_standard_edition".to_sym, configurable_document_type: "test_type")
      child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
      create(:parent_child_relationship, parent_edition:, child_document: child_edition.document)
      child_edition.reload

      assert_not child_edition.parent_publication_requirement_met?
      assert_not child_edition.valid?(:publish)
      assert_includes child_edition.errors[:base], "You need to publish the test type page before you can publish this child page."
    end
  end

  test "cannot be published if its parent has been previously published but subsequently re-editioned, and the child is associated only with the draft parent" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))
    parent_edition = create(:published_standard_edition, configurable_document_type: "test_type")
    parent_second_edition = parent_edition.reload.create_draft(create(:writer))
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition: parent_second_edition, child_document: child_edition.document)
    child_edition.reload

    assert_not child_edition.parent_publication_requirement_met?
    assert_not child_edition.valid?(:publish)
    assert_includes child_edition.errors[:base], "You need to publish the test type page before you can publish this child page."
  end

  test "can be published if its parent was in draft when it was created but has since been published and editioned" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type"))
    parent_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    child_edition = create(:draft_standard_edition, configurable_document_type: "test_type")
    create(:parent_child_relationship, parent_edition:, child_document: child_edition.document)
    child_edition.reload

    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    parent_edition.reload.create_draft(create(:writer))

    assert child_edition.parent_publication_requirement_met?
    assert_empty child_edition.unmet_publishing_prerequisites
    child_edition.valid?(:publish)
    assert_empty child_edition.errors[:base]
  end

  test "validates that the parent edition is in a pre-publication state on create" do
    test_type = build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [
          {
            "document_type" => "test_type",
          },
        ],
      },
    })
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")

    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition.build_parent_relationship(parent_edition: parent_edition, child_document: child_edition.document)

    assert_not child_edition.parent_relationship.valid?
    assert_includes child_edition.parent_relationship.errors[:parent_edition_id], "You must create a draft parent page before creating child pages."

    assert_not child_edition.valid?
    assert_includes child_edition.errors[:parent_edition_id], "You must create a draft parent page before creating child pages."
  end

  test "can edit and save existing child edition if parent has been published" do
    test_type = build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [
          {
            "document_type" => "test_type",
          },
        ],
      },
    })
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:standard_edition, configurable_document_type: "test_type", parent_edition_id: parent_edition.id)

    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!

    assert child_edition.valid?
  end

  test "only_descended_from_one_parent validation works correctly" do
    test_type = build_configurable_document_type("test_type", {
      "settings" => {
        "allowed_child_document_types" => [
          {
            "document_type" => "test_type",
          },
        ],
      },
    })
    ConfigurableDocumentType.setup_test_types(test_type)

    parent_edition = create(:standard_edition, configurable_document_type: "test_type")
    child_edition = create(:standard_edition, configurable_document_type: "test_type")
    create(
      :parent_child_relationship,
      parent_edition: parent_edition,
      child_document: child_edition.document,
    )

    another_parent_edition = create(:standard_edition, configurable_document_type: "test_type")

    child_edition.build_parent_relationship(
      parent_edition: another_parent_edition,
      child_document: child_edition.document,
    )

    assert_not child_edition.valid?
    assert_includes child_edition.errors[:parent_edition_id], "must have the same document as previous parent edition"
  end

  test "is invalid without a parent when the type requires one" do
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "requires_parent" => true },
    }))

    child_edition = build(:standard_edition, configurable_document_type: "test_type")

    assert_not child_edition.valid?
    assert_includes child_edition.errors[:parent_edition_id], "must be set. Create this page from its parent page"
  end

  test "a published child of a type that requires a parent can be redrafted" do
    ConfigurableDocumentType.setup_test_types(
      build_configurable_document_type("parent_type", {
        "settings" => { "allowed_child_document_types" => [{ "document_type" => "child_type" }] },
      }).merge(build_configurable_document_type("child_type", {
        "settings" => { "requires_parent" => true },
      })),
    )
    parent_edition = create(:standard_edition, configurable_document_type: "parent_type")
    child_edition = create(:standard_edition, configurable_document_type: "child_type", parent_edition_id: parent_edition.id)
    parent_edition.major_change_published_at = Time.zone.now
    parent_edition.force_publish!
    child_edition.major_change_published_at = Time.zone.now
    child_edition.force_publish!

    draft = child_edition.create_draft(create(:writer))

    assert draft.persisted?
    assert_equal parent_edition.document, draft.parent_edition.document
  end

  describe "changing the parent of a saved edition" do
    setup do
      ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
        "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
      }))
      @parent_edition = create(:standard_edition, configurable_document_type: "test_type")
      @child_edition = create(:standard_edition, configurable_document_type: "test_type", parent_edition_id: @parent_edition.id)
    end

    test "is invalid when moving a child to a different parent" do
      another_parent_edition = create(:standard_edition, configurable_document_type: "test_type")

      @child_edition.parent_edition_id = another_parent_edition.id

      assert_not @child_edition.valid?
      assert_includes @child_edition.errors[:parent_edition_id], "cannot be changed after the page has been created"
      assert_equal [@parent_edition.id], ParentChildRelationship.where(child_document: @child_edition.document).pluck(:parent_edition_id)
    end

    test "is invalid when removing the parent from a child" do
      @child_edition.parent_edition_id = ""

      assert_not @child_edition.valid?
      assert_includes @child_edition.errors[:parent_edition_id], "cannot be changed after the page has been created"
      assert_equal [@parent_edition.id], ParentChildRelationship.where(child_document: @child_edition.document).pluck(:parent_edition_id)
    end

    test "is invalid when giving an edition itself as its parent" do
      @parent_edition.parent_edition_id = @parent_edition.id

      assert_not @parent_edition.valid?
      assert_includes @parent_edition.errors[:parent_edition_id], "cannot be changed after the page has been created"
      assert_not ParentChildRelationship.exists?(child_document: @parent_edition.document)
    end

    test "is valid when the existing parent is given again" do
      @child_edition.parent_edition_id = @parent_edition.id.to_s

      assert @child_edition.valid?
    end
  end
end
