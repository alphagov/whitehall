require "test_helper"

class Admin::FeaturesHelperTest < ActionView::TestCase
  extend Minitest::Spec::DSL
  setup do
    topical_event_type = build_configurable_document_type("topical_event", { "settings" => { "features" => { "enabled" => true } } })
    test_type_with_topical_event_association = build_configurable_document_type("test_type", { "associations" => [
      {
        "key" => "topical_event_documents",
      },
    ] })
    ConfigurableDocumentType.setup_test_types(topical_event_type.merge(test_type_with_topical_event_association))
  end

  context "for standard editions" do
    test "#featurable_editions_for_feature_list filters out any edition in the feature list" do
      edition = create(
        :published_standard_edition,
        :with_organisations,
        configurable_document_type: "topical_event",
      )

      featured_edition_1 = create(:published_standard_edition, :with_organisations, title: "Edition 1")
      featured_edition_2 = create(:published_standard_edition, :with_organisations, title: "Edition 2")
      unfeatured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 3")
      feature_list = edition.feature_lists.create!(locale: edition.primary_locale)

      create(:feature, feature_list:, document: featured_edition_1.document)
      create(:feature, feature_list:, document: featured_edition_2.document)

      featurable_editions_for_feature_list = featurable_editions_for_feature_list([featured_edition_1, featured_edition_2, unfeatured_edition], feature_list)

      assert_equal [unfeatured_edition], featurable_editions_for_feature_list
    end

    test "#featurable_editions_for_feature_list returns a list of editions for the specified locale" do
      edition = create(
        :published_standard_edition,
        :with_organisations,
        :translated,
        primary_locale: :en,
        translated_into: %w[cy],
        configurable_document_type: "topical_event",
      )

      unfeatured_edition = create(:published_standard_edition,
                                  :with_organisations,
                                  :translated,
                                  primary_locale: :en,
                                  translated_into: %w[cy],
                                  title: "Unfeatured edition")
      feature_list = edition.feature_lists.create!(locale: :cy)
      featurable_editions_for_feature_list = featurable_editions_for_feature_list([unfeatured_edition], feature_list)

      assert_equal with_locale(:cy) { unfeatured_edition.title }, featurable_editions_for_feature_list.first.title
    end

    test "#featurable_editions_for_feature_list filters out any edition without a translation in the feature list's locale" do
      edition = create(
        :published_standard_edition,
        :with_organisations,
        configurable_document_type: "topical_event",
      )

      english_edition = create(:published_standard_edition, :with_organisations, title: "English edition")
      welsh_only_edition = create(:published_standard_edition, :with_organisations, :translated, translated_into: %w[cy], title: "Welsh only edition")
      welsh_only_edition.translations.find_by!(locale: :en).destroy!
      feature_list = edition.feature_lists.create!(locale: :en)

      featurable_editions_for_feature_list = featurable_editions_for_feature_list([english_edition, welsh_only_edition.reload], feature_list)

      assert_equal [english_edition], featurable_editions_for_feature_list
    end
  end

  context "query count" do
    test "#featurable_editions_for_feature_list only queries the feature list once overall, not once for every edition" do
      organisation = create(:organisation)
      feature_list = organisation.feature_lists.create!(locale: :en)
      featured_edition = create(:published_standard_edition, :with_organisations)
      create(:feature, feature_list:, document: featured_edition.document)
      editions = [featured_edition] + build_stubbed_list(:published_standard_edition, 5, :with_organisations)

      queries = count_queries { featurable_editions_for_feature_list(editions, feature_list) }

      assert_equal 1, queries
    end
  end

  context "for legacy editions" do
    test "#featurable_editions_for_feature_list filters out any edition in the feature list" do
      organisation = create(:organisation)

      featured_edition_1 = create(:published_standard_edition, :with_organisations, title: "Edition 1")
      featured_edition_2 = create(:published_standard_edition, :with_organisations, title: "Edition 2")
      unfeatured_edition = create(:published_standard_edition, :with_organisations, title: "Edition 3")
      feature_list = organisation.feature_lists.create!(locale: :en)

      create(:feature, feature_list:, document: featured_edition_1.document)
      create(:feature, feature_list:, document: featured_edition_2.document)

      featurable_editions_for_feature_list = featurable_editions_for_feature_list([featured_edition_1, featured_edition_2, unfeatured_edition], feature_list)

      assert_equal [unfeatured_edition], featurable_editions_for_feature_list
    end

    test "#featurable_editions_for_feature_list returns a list of editions for the specified locale" do
      organisation = create(:organisation, translated_into: %i[de])

      unfeatured_edition = create(:published_standard_edition,
                                  :with_organisations,
                                  :translated,
                                  primary_locale: :en,
                                  translated_into: %w[de],
                                  title: "Unfeatured edition")
      feature_list = organisation.feature_lists.create!(locale: :de)
      featurable_editions_for_feature_list = featurable_editions_for_feature_list([unfeatured_edition], feature_list)

      assert_equal with_locale(:de) { unfeatured_edition.title }, featurable_editions_for_feature_list.first.title
    end
  end

  context "#featurable_editions_total_count" do
    test "returns the number of featurable editions when all results fit on one page" do
      paginator = stub(total_pages: 1, total_count: 3)
      featurable_editions = [build(:edition), build(:edition)]

      assert_equal 2, featurable_editions_total_count(paginator, featurable_editions)
    end

    test "returns zero when every result on the only page is already featured" do
      paginator = stub(total_pages: 1, total_count: 1)

      assert_equal 0, featurable_editions_total_count(paginator, [])
    end

    test "returns the paginator's total count when results span several pages" do
      paginator = stub(total_pages: 2, total_count: 20)
      featurable_editions = [build(:edition)]

      assert_equal 20, featurable_editions_total_count(paginator, featurable_editions)
    end
  end
end
