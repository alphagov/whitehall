require "test_helper"
require "capybara/rails"

class Admin::EditionsControllerTest < ActionController::TestCase
  include Capybara::DSL
  include Admin::EditionRoutesHelper

  setup do
    login_as :writer
  end

  should_be_an_admin_controller

  test "should pass filter parameters to an edition filter" do
    stub_filter = stub_edition_filter
    Admin::EditionFilter.expects(:new).with(anything, anything, has_entries(state: "draft", type: "publication")).returns(stub_filter)

    get :index, params: { state: :draft, type: :publication }
  end

  test "should not pass blank parameters to the edition filter" do
    stub_filter = stub_edition_filter
    Admin::EditionFilter.expects(:new).with(anything, anything, Not(has_key(:author))).returns(stub_filter)

    get :index, params: { state: :draft, author: "" }
  end

  test 'should add state param set to "active" if none is supplied' do
    stub_filter = stub_edition_filter
    Admin::EditionFilter.expects(:new).with(anything, anything, has_entry(state: "active")).returns(stub_filter)

    get :index, params: { type: :publication }
  end

  test "diffing against a previous version" do
    publication = create(:draft_publication)
    editor = create(:departmental_editor)
    publication.first_published_at = Time.zone.now
    publication.major_change_published_at = Time.zone.now
    force_publish(publication)
    draft_publication = Timecop.freeze 1.hour.from_now do
      publication.reload.create_draft(editor)
    end

    get :diff, params: { id: draft_publication, audit_trail_entry_id: draft_publication.previous_edition.id }

    assert_response :success
    assert_template :diff
    assert_equal draft_publication, assigns(:edition)
    assert_equal publication, assigns(:audit_trail_entry)
  end

  test "revising the published edition should create a new draft edition" do
    published_edition = create(:published_publication)
    Edition.stubs(:find).returns(published_edition)
    draft_edition = create(:draft_publication)
    published_edition.expects(:create_draft).with(current_user).returns(draft_edition)

    post :revise, params: { id: published_edition }
  end

  test "revising the superseded edition - if it happens to also be the latest edition - should create a new draft edition from the first deleted edition after the superseded one" do
    document = create(:document)
    buggy_superseded_edition = create(:superseded_edition, document:, title: "First")
    create(:deleted_edition, document:, title: "Second")
    create(:deleted_edition, document:, title: "Third")

    post :revise, params: { id: buggy_superseded_edition }

    assert_equal(
      %w[superseded deleted deleted draft],
      Edition.unscoped.where(document_id: document.id).pluck(:state),
    )
    assert_equal("Second", document.latest_edition.title)
  end

  test "revising a published edition redirects to edit for the new draft" do
    published_edition = create(:published_publication)

    post :revise, params: { id: published_edition }

    draft_edition = Edition.last
    assert_redirected_to edit_admin_publication_path(draft_edition.reload)
  end

  test "failing to revise an edition should surface any ActiveRecord errors" do
    published_consultation = create(:consultation_with_public_feedback_html_attachment)
    public_feedback = published_consultation.public_feedback
    public_feedback.summary = <<~MARKDOWN
      Here is a simple footnote[^1]. With some additional text after it.

      [^1]: Footnote which is not allowed by consultations.
    MARKDOWN
    public_feedback.save!(validate: false)

    post :revise, params: { id: published_consultation }

    assert_redirected_to admin_consultation_path(published_consultation)
    assert_match(
      "Validation failed: Summary cannot include footnotes on this type of document (Summary includes '[^1]')",
      flash[:alert],
    )
  end

  test "failing to revise an edition should redirect to the existing draft" do
    published_edition = create(:published_publication)
    existing_draft = create(:draft_publication, document: published_edition.document)

    post :revise, params: { id: published_edition }

    assert_redirected_to edit_admin_publication_path(existing_draft)
    assert_match "There is already an active draft edition for this document", flash[:alert]
  end

  test "failing to revise an edition should redirect to the existing submitted edition" do
    published_edition = create(:published_publication)
    existing_submitted = create(:submitted_publication, document: published_edition.document)

    post :revise, params: { id: published_edition }

    assert_redirected_to edit_admin_publication_path(existing_submitted)
    assert_match "There is already an active submitted edition for this document", flash[:alert]
  end

  test "failing to revise an edition should redirect to the existing rejected edition" do
    published_edition = create(:published_publication)
    existing_rejected = create(:rejected_publication, document: published_edition.document)

    post :revise, params: { id: published_edition }

    assert_redirected_to edit_admin_publication_path(existing_rejected)
    assert_match "There is already an active rejected edition for this document", flash[:alert]
  end

  test "cookie for filters should expire after 30 minutes" do
    get :index, params: { state: :draft, type: :publication }
    Timecop.travel 31.minutes.from_now do
      get :index
      assert_nil cookies.encrypted[:document_filters]
    end
  end

  test "should remember standard filter options" do
    get :index, params: { state: :draft, type: "consultation" }
    assert_equal "consultation", cookies.encrypted[:document_filters]["type"]
  end

  test "should remember author filter options" do
    get :index, params: { state: :draft, author: current_user }
    assert_equal current_user.to_param, cookies.encrypted[:document_filters]["author"]
  end

  test "should remember organisation filter options" do
    organisation = create(:organisation)
    get :index, params: { state: :draft, organisation: }
    assert_equal organisation.to_param, cookies.encrypted[:document_filters]["organisation"]
  end

  test "should remember state filter options" do
    get :index, params: { state: :draft }
    assert_equal "draft", cookies.encrypted[:document_filters]["state"]
  end

  test "should remember title filter options" do
    get :index, params: { title: "test" }
    assert_equal "test", cookies.encrypted[:document_filters]["title"]
  end

  test "should remember 'only invalid editions' option" do
    get :index, params: { only_invalid_editions: "1" }
    assert_equal "1", cookies.encrypted[:document_filters]["only_invalid_editions"]
  end

  test "index should redirect to remembered filtered options if available" do
    organisation = create(:organisation)
    cookies.encrypted[:document_filters] = {
      value: {
        "state" => "submitted",
        "author" => current_user.to_param,
        "organisation" => organisation.to_param,
      },
    }

    get :index
    assert_redirected_to admin_editions_path(state: :submitted, author: current_user.to_param, organisation:)
  end

  test "index should redirect to remembered filtered options if selected filter is invalid" do
    organisation = create(:organisation)
    cookies.encrypted[:document_filters] = {
      value: {
        "state" => "submitted",
        "author" => current_user.to_param,
        "organisation" => organisation.to_param,
      },
    }
    get :index, params: { author: "invalid" }
    assert_redirected_to admin_editions_path(state: :submitted, author: current_user, organisation:)
    assert_equal "Author not found", flash[:alert]
    assert flash["html_safe"]
  end

  test "index should redirect to department if logged in with no remembered filters" do
    organisation = create(:organisation)
    login_as create(:departmental_editor, organisation:)
    get :index
    assert_redirected_to admin_editions_path(organisation: organisation.id, state: :active)
  end

  test "index should redirect to active editions without an organisation filter if logged in as a GDS Admin" do
    organisation = create(:organisation)
    login_as create(:gds_admin, organisation:)
    get :index
    assert_redirected_to admin_editions_path(state: :active)
  end

  test "index should redirect to default filtered options if filter is invalid and there are no remembered filters" do
    organisation = create(:organisation)
    login_as create(:departmental_editor, organisation:)
    get :index, params: { from_date: "45/22/2222", to_date: "45/22/2222" }
    assert_redirected_to admin_editions_path(organisation: organisation.id, state: :active)
    assert_includes flash[:alert], "The 'From date' is incorrect. It should be dd/mm/yyyy"
    assert_includes flash[:alert], "The 'To date' is incorrect. It should be dd/mm/yyyy"
    assert flash["html_safe"]
  end

  view_test "should not show published editions as force published" do
    publication = create(:published_publication)
    get :index, params: { state: :published, type: :publication }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: publication.title
      assert_select ".govuk-table__cell:nth-child(3)", text: "Published"
    end
  end

  view_test "should show force published editions as force published" do
    publication = create(:published_publication, force_published: true)
    get :index, params: { state: :published, type: :publication }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: publication.title
      assert_select ".govuk-table__cell:nth-child(3)", text: "Force published"
    end
  end

  view_test "should show force published editions when the filter is active" do
    publication = create(:published_publication, force_published: true)
    get :index, params: { state: :force_published, type: :publication }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: publication.title
      assert_select ".govuk-table__cell:nth-child(3)", text: "Force published"
    end
  end

  view_test "should display state information when viewing all active editions" do
    draft_edition = create(:draft_publication)
    submitted_edition = create(:submitted_publication)
    rejected_edition = create(:rejected_publication)
    published_edition = create(:published_consultation)

    get :index, params: { state: :active }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: draft_edition.title do |cell|
        cell.first.parent.xpath("td[3]").text.strip == "Draft"
      end
    end

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: submitted_edition.title do |cell|
        cell.first.parent.xpath("td[3]").text.strip == "Submitted"
      end
    end

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: rejected_edition.title do |cell|
        cell.first.parent.xpath("td[3]").text.strip == "Rejected"
      end
    end

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: published_edition.title do |cell|
        cell.first.parent.xpath("td[3]").text.strip == "Published"
      end
    end
  end

  view_test "index should not display limited access editions which I don't have access to" do
    my_organisation = create(:organisation)
    other_organisation = create(:organisation)
    login_as create(:writer, organisation: my_organisation)
    accessible = [
      create(:draft_publication),
      create(:draft_publication, :access_limited_by_organisations, publication_type: PublicationType::NationalStatistics, organisations: [my_organisation]),
      create(:draft_publication, publication_type: PublicationType::NationalStatistics, access_limiting: "none", organisations: [other_organisation]),
    ]
    inaccessible = create(:draft_publication, :access_limited_by_organisations, publication_type: PublicationType::NationalStatistics, organisations: [other_organisation])

    get :index, params: { state: :active }

    accessible.each do |edition|
      assert_select ".govuk-table__header:nth-child(1)", text: edition.title
    end
    refute_select ".govuk-table__header:nth-child(1)", text: inaccessible.title
  end

  view_test "index should indicate the protected status of limited access editions which I do have access to" do
    my_organisation = create(:organisation)
    login_as create(:writer, organisation: my_organisation)
    publication = create(:draft_publication, :access_limited_by_organisations, publication_type: PublicationType::NationalStatistics, organisations: [my_organisation])

    get :index, params: { state: :active }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: publication.title
      assert_select ".govuk-table__cell:nth-child(3)", text: "Draft Limited access"
    end
  end

  view_test "GET :index admin do not see a view link, but are given a link to edit acccess controls when an access limited edition doesn't belong to their org" do
    login_as create(:gds_admin)
    publication = create(:draft_publication, :access_limited_by_organisations)

    get :index, params: { state: :active }

    assert_select ".govuk-table__row" do
      assert_select ".govuk-table__header:nth-child(1)", text: publication.title
      assert_select ".govuk-table__cell:nth-child(3)", text: "Draft Limited access"
      assert_select ".govuk-table__cell:nth-child(4) a[href='#{edit_access_limited_admin_edition_path(publication)}']", text: "Edit access for #{publication.title}"
      assert_select ".govuk-table__cell:nth-child(4) .govuk-link", text: "View #{publication.title}", count: 0
    end
  end

  test "prevents revising of access-limited editions" do
    my_organisation = create(:organisation)
    other_organisation = create(:organisation)
    login_as create(:writer, organisation: my_organisation)
    inaccessible = create(:draft_publication, :access_limited_by_organisations, publication_type: PublicationType::NationalStatistics, organisations: [other_organisation])

    post :revise, params: { id: inaccessible }
    assert_response :forbidden
  end

  test "diff does not show an edition from a different document" do
    my_organisation = create(:organisation)
    other_organisation = create(:organisation)
    login_as create(:writer, organisation: my_organisation)
    accessible = create(:draft_publication, organisations: [my_organisation])
    inaccessible = create(:draft_publication, :access_limited_by_organisations, organisations: [other_organisation])

    assert_not_equal accessible.document, inaccessible.document
    assert_raise(ActiveRecord::RecordNotFound) do
      get :diff, params: { id: accessible, audit_trail_entry_id: inaccessible.id }
    end
  end

  test "diff is forbidden if the user cannot see the edition being compared against" do
    my_organisation = create(:organisation)
    other_organisation = create(:organisation)
    login_as create(:writer, organisation: my_organisation)
    inaccessible = create(:superseded_publication, :access_limited_by_organisations, organisations: [other_organisation])
    accessible = create(:draft_publication, document: inaccessible.document, organisations: [my_organisation])

    get :diff, params: { id: accessible, audit_trail_entry_id: inaccessible.id }

    assert_response :forbidden
  end

  test "passes raw JSON to the export job" do
    login_as :gds_editor
    Admin::EditionFilter.any_instance.stubs(exportable?: true)

    stub = proc do |params, _user_id|
      assert_not params.instance_of?(ActiveSupport::HashWithIndifferentAccess)
    end

    DocumentListExportJob.stub :perform_async, stub do
      post :export,
           params: {
             include_last_author: true,
             include_link_check_report: true,
             include_unpublishing: true,
             state: "active",
           }
    end
  end

  view_test "prevents oversized exports" do
    login_as :gds_editor
    Admin::EditionFilter.any_instance.stubs(exportable?: false)
    post :export,
         params: {
           include_last_author: true,
           include_link_check_report: true,
           include_unpublishing: true,
           state: "active",
         }
    assert_equal "The document list is too large for export", flash[:alert]
    assert_not flash["html_safe"]
  end

  test "update_bypass_id generates a preview token and redirects with a notice" do
    edition = create(:draft_publication)

    patch :update_bypass_id, params: { id: edition }

    assert_not_nil edition.reload.auth_bypass_id
    assert_redirected_to admin_publication_path(edition)
    assert_equal "New document preview link generated", flash[:notice]
  end

  test "destroy_bypass_id deletes the preview token and redirects with a notice" do
    edition = create(:draft_publication, :with_auth_bypass_id)
    assert_not_nil edition.auth_bypass_id

    delete :destroy_bypass_id, params: { id: edition }

    assert_nil edition.reload.auth_bypass_id
    assert_redirected_to admin_publication_path(edition)
    assert_equal "Document preview link deleted", flash[:notice]
  end

private

  def stub_edition_filter(attributes = {})
    default_attributes = {
      editions: Kaminari.paginate_array(attributes[:editions] || []).page(1),
      page_title: "",
      edition_state: "",
      valid?: true,
      options: {},
      hide_type: false,
    }
    stub("edition filter", default_attributes.merge(attributes.except(:editions)))
  end
end
