require "test_helper"

class CorporateInformationPageTest < ActiveSupport::TestCase
  test "creating a new corporate information page republishes the owning organisation" do
    test_object = create(:organisation)
    Whitehall::PublishingApi.expects(:republish_async).with(test_object).once
    create(:corporate_information_page, organisation: test_object)
  end

  test "updating an existing corporate information page republishes the owning organisation" do
    test_object = build_stubbed(:organisation)
    corporate_information_page = create(:corporate_information_page, organisation: test_object)
    corporate_information_page.external = true
    Whitehall::PublishingApi.expects(:republish_async).with(test_object).once
    corporate_information_page.save!
  end

  test "deleting a corporate information page republishes the owning organisation" do
    test_object = build_stubbed(:organisation)
    corporate_information_page = create(:corporate_information_page, organisation: test_object)
    Whitehall::PublishingApi.expects(:republish_async).with(test_object).once
    corporate_information_page.destroy!
  end

  test "corporate information pages cannot be previously published" do
    assert_not build(:corporate_information_page).previously_published
  end

  test "base_path is nil when no organisation is present" do
    corporate_information_page = build_stubbed(:corporate_information_page, organisation: nil)
    assert_nil corporate_information_page.base_path
  end

  test "base_path appends the Corporate Information Page path to the associated Organisation base_path" do
    organisation = create(:organisation)
    corporate_information_page = build_stubbed(
      :corporate_information_page,
      organisation:,
    )

    assert_equal "/government/organisations/#{organisation.name}/about/#{corporate_information_page.slug}", corporate_information_page.base_path
  end

  test "base_path appends /about to the associated Organisation base_path when about page" do
    organisation = create(:organisation)
    corporate_information_page = create(
      :about_corporate_information_page,
      organisation:,
    )

    assert_equal "/government/organisations/#{organisation.name}/about", corporate_information_page.base_path
  end

  test "republishes owning organisation after commit when present" do
    organisation = build_stubbed(:organisation)
    corporate_information_page = create(:corporate_information_page, organisation:)

    Whitehall::PublishingApi.expects(:republish_async).with(organisation).once

    corporate_information_page.update!(body: "new body")
  end

  test "does not republish owning organisation when absent" do
    corporate_information_page = create(:corporate_information_page, organisation: nil)

    Whitehall::PublishingApi.expects(:republish_async).never

    corporate_information_page.update!(body: "new body")
  end

  # moved over from duplicate test file
  def self.should_be_invalid_without(type, attribute_name)
    test "#{type} should be invalid without #{attribute_name}" do
      document = build(type, attribute_name => nil)
      assert_not document.valid?
    end
  end

  should_be_invalid_without(:corporate_information_page, :corporate_information_page_type)
  should_be_invalid_without(:corporate_information_page, :body)

  test "AboutUs pages do not require a body" do
    corporate_information_page = build(
      :corporate_information_page,
      body: "",
      corporate_information_page_type_id: CorporateInformationPageType::AboutUs.id,
    )

    assert corporate_information_page.valid?
  end

  test "should be invalid if a CIP of the same type already exists for the organisation" do
    organisation = build_stubbed(:organisation)
    corporate_information_page1 = build(
      :corporate_information_page,
      organisation:,
      corporate_information_page_type: CorporateInformationPageType::AboutUs,
      state: "published",
      major_change_published_at: Time.zone.now,
    )
    corporate_information_page1.save!

    corporate_information_page2 = build(
      :corporate_information_page,
      organisation:,
      corporate_information_page_type: CorporateInformationPageType::AboutUs,
    )
    assert_not corporate_information_page2.valid?

    assert corporate_information_page2.errors.full_messages.include?("Another 'About' page was already published for this organisation")
  end

  test "should be valid if it is a new draft of the same document" do
    organisation = build_stubbed(:organisation)
    corporate_information_page1 = build(
      :corporate_information_page,
      organisation:,
      corporate_information_page_type: CorporateInformationPageType::AboutUs,
      state: "published",
      major_change_published_at: Time.zone.now,
    )
    corporate_information_page1.save!

    corporate_information_page2 = build(
      :corporate_information_page,
      organisation:,
      corporate_information_page_type: CorporateInformationPageType::AboutUs,
      document_id: corporate_information_page1.document_id,
      state: "draft",
    )
    assert corporate_information_page2.valid?
  end

  test "with_translations scope loads corporate information pages despite not have titles explicitly saved" do
    cip1 = create(:corporate_information_page, title: nil)
    cip2 = create(:corporate_information_page, title: "Should not be saved")

    assert_equal [cip1, cip2], CorporateInformationPage.with_translations
  end

  test "should derive title from type" do
    organisation = build(:organisation, name: "Department for Business and Trade", acronym: "DBT")
    corporate_information_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::TermsOfReference)
    assert_equal "Terms of reference - Department for Business and Trade", corporate_information_page.title
  end

  test "should not append organisation name when calling `title_without_organisation`" do
    organisation = build(:organisation, name: "Department for Business and Trade", acronym: "DBT")
    corporate_information_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::TermsOfReference)
    assert_equal "Terms of reference", corporate_information_page.title_without_organisation
  end

  test "should not append organisation name to titles that already include it" do
    organisation = build(:organisation, name: "Department for Business and Trade", acronym: "DBT")
    corporate_information_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::Statistics)
    assert_equal "Statistics at DBT", corporate_information_page.title
    assert_equal "Statistics at DBT", corporate_information_page.title_without_organisation
  end

  test "should translate title, including the organisation's Welsh name" do
    organisation = build(:organisation, name: "Wales Office", translated_into: { cy: { name: "Swyddfa Cymru" } })
    welsh_language_scheme_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::WelshLanguageScheme)
    assert_equal "Welsh language scheme - Wales Office", welsh_language_scheme_page.title
    I18n.with_locale(:cy) do
      assert_equal "Cynllun iaith Gymraeg - Swyddfa Cymru", welsh_language_scheme_page.title
    end
  end

  test "should fall back to the organisation's English name in a translated title if it has no translation" do
    organisation = build(:organisation, name: "Department for Business and Trade")
    welsh_language_scheme_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::WelshLanguageScheme)
    I18n.with_locale(:cy) do
      assert_equal "Cynllun iaith Gymraeg - Department for Business and Trade", welsh_language_scheme_page.title
    end
  end

  test "should derive title from type and interpolate organisation acronym" do
    organisation = build(:organisation, acronym: "DCLG")
    corporate_information_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::Recruitment)
    assert_equal "Working for DCLG", corporate_information_page.title
  end

  test "should derive title from type and interpolate organisation name if no acronym" do
    organisation = build(:organisation, acronym: nil, name: "Department for Communities and Local Government")
    corporate_information_page = build(:corporate_information_page, organisation:, corporate_information_page_type: CorporateInformationPageType::Recruitment)
    assert_equal "Working for the Department for Communities and Local Government", corporate_information_page.title
  end

  test "should derive slug from type" do
    corporate_information_page = build(:corporate_information_page, corporate_information_page_type: CorporateInformationPageType::TermsOfReference)
    assert_equal "terms-of-reference", corporate_information_page.slug
  end

  test "can find type by slug" do
    assert_equal CorporateInformationPageType::TermsOfReference, CorporateInformationPageType.find("terms-of-reference")
  end

  test "when finding type by slug, raises if not found" do
    assert_raise ActiveRecord::RecordNotFound do
      CorporateInformationPageType.find("does-not-exist")
    end
  end

  test "#alternative_format_contact_email delegates to organisation" do
    email = stub("email")
    organisation = build(:organisation)
    organisation.expects(:alternative_format_contact_email).returns(email)
    corporate_information_page = build(:corporate_information_page, organisation:)

    assert_equal email, corporate_information_page.alternative_format_contact_email
  end

  test "#alternative_format_provider should be the owning organisaiton" do
    corporate_information_page = build(:corporate_information_page)

    assert_equal corporate_information_page.alternative_format_provider, corporate_information_page.organisation
  end

  test "#alternative_format_provider_required? should be true if an attachment is a file attachment" do
    corporate_information_page = build(:corporate_information_page)
    corporate_information_page.attachments << build(:file_attachment)

    assert corporate_information_page.alternative_format_provider_required?
  end

  test "#alternative_format_provider_required? should be false if there are no file attachments" do
    corporate_information_page = build(:corporate_information_page)
    corporate_information_page.attachments << build(:html_attachment)

    assert_not corporate_information_page.alternative_format_provider_required?
  end

  test "#alternative_format_provider_required? should be false if there are no attachments" do
    corporate_information_page = build(:corporate_information_page)

    assert_not corporate_information_page.alternative_format_provider_required?
  end

  test "should be able to get corporate information pages for a particular menu" do
    organisation = create(:organisation_with_alternative_format_contact_email)

    by_menu_heading = {
      our_information: [
        CorporateInformationPageType::Statistics,
        CorporateInformationPageType::OurEnergyUse,
        CorporateInformationPageType::ComplaintsProcedure,
        CorporateInformationPageType::TermsOfReference,
        CorporateInformationPageType::OurGovernance,
        CorporateInformationPageType::Membership,
        CorporateInformationPageType::OfficeAccessAndOpeningTimes,
        CorporateInformationPageType::MediaEnquiries,
        CorporateInformationPageType::AccessibleDocumentsPolicy,
        CorporateInformationPageType::ModernSlaveryStatement,
      ],
      jobs_and_contracts: [
        CorporateInformationPageType::Procurement,
        CorporateInformationPageType::Recruitment,
      ],
      other: [
        CorporateInformationPageType::PublicationScheme,
        CorporateInformationPageType::WelshLanguageScheme,
        CorporateInformationPageType::PersonalInformationCharter,
        CorporateInformationPageType::SocialMediaUse,
        CorporateInformationPageType::AboutOurServices,
      ],
    }

    by_menu_heading.values.flatten.each do |type|
      create(:corporate_information_page, organisation:, corporate_information_page_type: type)
    end

    by_menu_heading.each_key do |menu_heading|
      assert_same_elements by_menu_heading[menu_heading], organisation.corporate_information_pages.by_menu_heading(menu_heading).map(&:corporate_information_page_type)
    end
  end

  test "republishes the 'About us' CIP if another CIP is saved" do
    org = build_stubbed(:organisation, govuk_status: "live")
    about_us = create(
      :corporate_information_page,
      :published,
      organisation: org,
      corporate_information_page_type_id: CorporateInformationPageType::AboutUs.id,
    )
    other_page = create(
      :corporate_information_page,
      :published,
      organisation: org,
    )
    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with("bulk_republishing", about_us.document_id, true).once
    other_page.touch
  end

  test "does not republish the 'About us' CIP if it is saved" do
    org = build_stubbed(:organisation, govuk_status: "live")
    about_us = create(
      :corporate_information_page,
      :published,
      organisation: org,
      corporate_information_page_type_id: CorporateInformationPageType::AboutUs.id,
    )
    PublishingApiDocumentRepublishingJob.expects(:perform_async_in_queue).with("bulk_republishing", about_us.document_id, true).never
    about_us.touch
  end

  test "is rendered by frontend" do
    assert CorporateInformationPage.new.rendering_app == Whitehall::RenderingApp::FRONTEND
  end
end
