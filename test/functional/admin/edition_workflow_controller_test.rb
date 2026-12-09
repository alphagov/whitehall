require "test_helper"

class Admin::EditionWorkflowControllerTest < ActionController::TestCase
  should_be_an_admin_controller

  setup do
    @user = login_as(:departmental_editor)
  end

  test "publish publishes the given edition on behalf of the current user and redirects back to filtered search view" do
    session_filters = {
      "type" => "publication",
      "state" => "submitted",
      "page" => "3",
    }
    cookies.encrypted[:document_filters] = {
      value: session_filters,
    }

    stub_publishing_api_registration_for(submitted_edition)
    post :publish, params: { id: submitted_edition, lock_version: submitted_edition.lock_version }

    assert_redirected_to admin_editions_path(session_filters)
    assert_equal "The document #{submitted_edition.title} has been published", flash[:notice]
    assert submitted_edition.reload.published?
    assert_equal @user, submitted_edition.published_by
  end

  test "publish redirects back to the edition with an error message if edition cannot be published" do
    published_edition = create(:published_publication)

    post :publish, params: { id: published_edition, lock_version: published_edition.lock_version }
    assert_redirected_to admin_publication_path(published_edition)
    assert_equal "An edition that is published cannot be published", flash[:alert]
  end

  test "publish redirects back to the edition with an error message if the edition is stale" do
    old_lock_version = submitted_edition.lock_version
    submitted_edition.touch
    post :publish, params: { id: submitted_edition, lock_version: old_lock_version }

    assert_redirected_to admin_publication_path(submitted_edition)
    assert_equal "This document has been edited since you viewed it; you are now viewing the latest version", flash[:alert]
  end

  test "publish responds with 422 if missing a lock version" do
    post :publish, params: { id: submitted_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "GET #confirm_force_publish renders force publishing form" do
    stub_publishing_api_links_with_taxons(draft_edition.content_id, %w[a-taxon-content-id])
    get :confirm_force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_response :success
    assert_template :confirm_force_publish
  end

  test "GET #confirm_force_publish redirects when edition must tagged be taxons but is not" do
    TaxonValidator.any_instance.unstub(:validate)
    stub_publishing_api_links_with_taxons(draft_edition.content_id, [])

    get :confirm_force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_response :redirect
  end

  test "POST #force_publish with radio chosen as urgent force publishes the edition" do
    stub_publishing_api_links_with_taxons(draft_edition.content_id, %w[a-taxon-content-id])
    stub_publishing_api_registration_for(draft_edition)
    post :force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version, reason: "urgent" }

    assert_redirected_to admin_editions_path(state: :published)
    assert draft_edition.reload.force_published?
  end

  test "POST #force_publish with 'other' option records the reason entered" do
    stub_publishing_api_links_with_taxons(draft_edition.content_id, %w[a-taxon-content-id])
    stub_publishing_api_registration_for(draft_edition)
    post :force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version, reason: "other", other_reason: "Custom reason" }

    assert_redirected_to admin_editions_path(state: :published)
    assert draft_edition.reload.force_published?
    assert_equal "Force published: Custom reason", draft_edition.editorial_remarks.last.body
  end

  test "POST #force_publish without a reason is not allowed" do
    post :force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "You cannot force publish a document without a reason", flash[:alert]
    assert draft_edition.reload.draft?
  end

  test "POST #force_publish with 'other' and a blank reason is not allowed" do
    post :force_publish, params: { id: draft_edition, lock_version: draft_edition.lock_version, reason: "other", other_reason: "" }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "You cannot force publish a document without a reason", flash[:alert]
    assert draft_edition.reload.draft?
  end

  test "schedule schedules the given edition on behalf of the current user" do
    editor = create(:departmental_editor)
    submitted_edition(submitter: editor, scheduled_publication: 1.day.from_now)
    post :schedule, params: { id: submitted_edition, lock_version: submitted_edition.lock_version }

    assert_redirected_to admin_editions_path(state: :scheduled)
    assert submitted_edition.reload.scheduled?
    assert_equal "The document #{submitted_edition.title} has been scheduled for publication", flash[:notice]
  end

  test "schedule redirects back to the edition with an error message if scheduling reports a failure" do
    scheduled_edition = create(:submitted_publication)
    post :schedule, params: { id: scheduled_edition, lock_version: scheduled_edition.lock_version }

    assert_redirected_to admin_publication_path(scheduled_edition)
    assert_equal "This edition does not have a scheduled publication date set", flash[:alert]
  end

  test "schedule redirects back to the edition with an error message if the edition is stale" do
    old_lock_version = submitted_edition(scheduled_publication: 1.day.from_now).lock_version
    acting_as(submitted_edition.creator) { submitted_edition.touch }
    post :schedule, params: { id: submitted_edition, lock_version: old_lock_version }

    assert_redirected_to admin_publication_path(submitted_edition)
    assert_equal "This document has been edited since you viewed it; you are now viewing the latest version", flash[:alert]
  end

  test "schedule responds with 422 if missing a lock version" do
    post :schedule, params: { id: draft_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "POST :force_schedule force schedules the edition" do
    draft_edition.update!(scheduled_publication: 1.day.from_now)
    post :force_schedule, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_editions_path(state: :scheduled)
    assert draft_edition.reload.scheduled?
    assert draft_edition.force_published?
  end

  test "unschedule unschedules the given edition on behalf of the current user" do
    scheduled_edition = create(:scheduled_publication)
    post :unschedule, params: { id: scheduled_edition, lock_version: scheduled_edition.lock_version }

    assert_redirected_to admin_editions_path(state: :submitted)
    assert scheduled_edition.reload.submitted?
  end

  test "unschedule redirects back to the edition with an error message if unscheduling reports a failure" do
    post :unschedule, params: { id: draft_edition, lock_version: draft_edition.lock_version }
    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "This edition is not scheduled for publication", flash[:alert]
  end

  test "unschedule responds with 422 if missing a lock version" do
    post :unschedule, params: { id: draft_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "submit submits the edition" do
    draft_edition = create(:draft_publication)
    post :submit, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert draft_edition.reload.submitted?
    assert_equal "Your document has been submitted for review by a second pair of eyes", flash[:notice]
  end

  test "submit rejects stale editions" do
    draft_edition = create(:draft_publication)
    old_lock_version = draft_edition.lock_version
    draft_edition.touch
    post :submit, params: { id: draft_edition, lock_version: old_lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "This document has been edited since you viewed it; you are now viewing the latest version", flash[:alert]
  end

  test "submit redirects back to the edition with an error message on validation error" do
    draft_edition.summary = nil
    draft_edition.save!(validate: false)
    post :submit, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "Unable to submit this edition because summary cannot be blank. Please edit it and try again.", flash[:alert]
  end

  test "submission error should read as a sentence when there are multiple validation errors" do
    draft_edition.summary = nil
    draft_edition.title = nil
    attachment = build(:file_attachment_with_no_assets)
    draft_edition.attachments << attachment
    draft_edition.save!(validate: false)
    post :submit, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "Unable to submit this edition because title cannot be blank, summary cannot be blank, and alternative format provider cannot be blank. Please edit it and try again.", flash[:alert]
  end

  test "submit responds with 422 if missing a lock version" do
    post :submit, params: { id: draft_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "reject redirects to the new editorial remark page to explain why the edition has been rejected" do
    submitted_publication = create(:submitted_publication)
    post :reject, params: { id: submitted_publication, lock_version: submitted_publication.lock_version }

    assert_redirected_to new_admin_edition_editorial_remark_path(submitted_publication)
    assert submitted_publication.reload.rejected?
  end

  test "reject notifies authors of rejection via email" do
    submitted_publication = create(:submitted_publication)
    post :reject, params: { id: submitted_publication, lock_version: submitted_publication.lock_version }

    assert_match %r{'#{submitted_publication.title}' was rejected by}, ActionMailer::Base.deliveries.last.body.to_s
  end

  test "reject responds with 422 if missing a lock version" do
    post :reject, params: { id: draft_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "approve_retrospectively marks the document as having been approved retrospectively and redirects back to the edition" do
    editor = create(:departmental_editor)
    acting_as(editor) { force_publish(draft_edition) }
    post :approve_retrospectively, params: { id: draft_edition, lock_version: draft_edition.lock_version }

    assert_redirected_to admin_publication_path(draft_edition)
    assert_equal "Thanks for reviewing; this document is no longer marked as force-published", flash[:notice]
    # Missing assertion here. Should check `force_published` is now false,
  end

  test "approve_retrospectively responds with 422 if missing a lock version" do
    post :approve_retrospectively, params: { id: draft_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "confirm_unpublish loads the edition and renders the confirm page" do
    login_as(create(:managing_editor))
    publication = create(:published_publication)
    get :confirm_unpublish, params: { id: publication, lock_version: publication.lock_version }

    assert_response :success
    assert_template :confirm_unpublish
    assert_equal publication, assigns(:edition)
  end

  view_test "confirm_unpublish describes the constraints of the alternative URL" do
    login_as(create(:managing_editor))
    publication = create(:published_publication)
    get :confirm_unpublish, params: { id: publication, lock_version: publication.lock_version }

    alternative_uris_constraints = <<~CONSTRAINTS
      Must be a GOV.UK URL or a link ending in:

        .caa.co.uk
        .independent-inquiry.uk
        .internationalaisafetyreport.org
        .judiciary.uk
        .nationalhighways.co.uk
        .nhs.uk
        .police.uk
        .pubscodeadjudicator.org.uk
        .ukri.org
    CONSTRAINTS
    alternative_uris_constraints = alternative_uris_constraints.strip.gsub(/\s+/, " ")

    assert_includes(
      css_select("div:has(> label[for='published_in_error_alternative_url']) + div").text.strip.gsub(/\s+/, " "),
      alternative_uris_constraints,
    )
    assert_includes(
      css_select("div:has(> label[for='consolidated_alternative_url']) + div").text.strip.gsub(/\s+/, " "),
      alternative_uris_constraints,
    )
  end

  view_test "confirm_unpublish links to the document on the National Archives" do
    login_as(create(:managing_editor))
    publication = create(:published_publication)
    get :confirm_unpublish, params: { id: publication, lock_version: publication.lock_version }

    assert_select "a[href='https://webarchive.nationalarchives.gov.uk/ukgwa/https://www.gov.uk#{publication.base_path}']", text: "must be live on the National Archives website"
  end

  test "confirm_unpublish loads up to the last 50 previous withdrawals" do
    # arbitrary limit to protect against unexpectedly large result sets that could cause performance issues
    login_as(create(:managing_editor))
    publication = create(:published_publication)
    create_list(:withdrawn_unpublishing, 60, edition: publication)
    get :confirm_unpublish, params: { id: publication, lock_version: publication.lock_version }

    all_withdrawals = publication.document.withdrawals
    loaded_withdrawals = assigns(:previous_withdrawals)

    assert_equal 50, loaded_withdrawals.count
    assert_equal all_withdrawals.last, loaded_withdrawals.last
    assert_equal all_withdrawals[9], loaded_withdrawals.first
  end

  test "unpublish is forbidden to non-Managing editors editors" do
    post :unpublish, params: { id: published_edition, lock_version: published_edition.lock_version }
    assert_response :forbidden
  end

  test "unpublish unpublishes the edition redirects back with a message" do
    login_as create(:managing_editor)
    unpublish_params = {
      unpublishing_reason_id: UnpublishingReason::PublishedInError.id,
      explanation: "Was classified",
    }
    post :unpublish, params: { id: published_edition, lock_version: published_edition.lock_version, unpublishing: unpublish_params }

    assert_redirected_to admin_publication_path(published_edition)
    assert_equal "This document has been unpublished and will no longer appear on the public website", flash[:notice]
    assert_equal "Was classified", published_edition.reload.unpublishing.explanation
  end

  test "#unpublish when the edition is being withdrawn sets an appropriate flash message for the user" do
    login_as create(:managing_editor)
    unpublish_params = {
      unpublishing_reason_id: UnpublishingReason::Withdrawn.id,
      explanation: "No longer government publication",
    }
    post :unpublish, params: { id: published_edition,
                               lock_version: published_edition.lock_version,
                               unpublishing: unpublish_params }

    assert_redirected_to admin_publication_path(published_edition)
    assert_equal "This document has been marked as withdrawn", flash[:notice]
    assert_equal "No longer government publication", published_edition.reload.unpublishing.explanation
  end

  test "#unpublish when creating a new withdrawal on a document that has previous withdrawals" do
    withdrawn = withdrawn_edition
    published_edition(document: withdrawn.document)

    login_as create(:managing_editor)
    unpublish_params = {
      unpublishing_reason_id: UnpublishingReason::Withdrawn.id,
      explanation: "No longer government publication",
    }
    post :unpublish, params: { id: published_edition,
                               lock_version: published_edition.lock_version,
                               unpublishing: unpublish_params,
                               previous_withdrawal_id: "new" }

    assert_redirected_to admin_publication_path(published_edition)
    assert_equal "This document has been marked as withdrawn", flash[:notice]
    assert_equal "No longer government publication", published_edition.reload.unpublishing.explanation
  end

  test "#unpublish when reusing a previous withdrawal" do
    withdrawn = withdrawn_edition
    published_edition(document: withdrawn.document)

    login_as create(:managing_editor)
    unpublish_params = { unpublishing_reason_id: UnpublishingReason::Withdrawn.id }
    post :unpublish, params: { id: published_edition,
                               lock_version: published_edition.lock_version,
                               unpublishing: unpublish_params,
                               previous_withdrawal_id: withdrawn.unpublishing.id }

    assert_redirected_to admin_publication_path(published_edition)
    assert_equal "This document has been marked as withdrawn", flash[:notice]
    assert_equal withdrawn_edition.unpublishing.explanation, published_edition.reload.unpublishing.explanation
  end

  test "#unpublish errors when withdrawing a document that has previous withdrawals but a previous_withdrawal_id wasn't selected" do
    withdrawn = withdrawn_edition
    published_edition(document: withdrawn.document)

    login_as create(:managing_editor)
    unpublish_params = { unpublishing_reason_id: UnpublishingReason::Withdrawn.id }
    post :unpublish, params: { id: published_edition,
                               lock_version: published_edition.lock_version,
                               unpublishing: unpublish_params }

    assert_response :success
    assert_template :confirm_unpublish
    assert_equal "Select which withdrawal date you want to use", flash[:alert]
    assert published_edition.reload.published?
  end

  view_test "#unpublish when there are validation errors re-renders the unpublish form" do
    login_as create(:managing_editor)
    unpublish_params = {
      unpublishing_reason_id: UnpublishingReason::Consolidated.id,
      alternative_url: "",
    }
    post :unpublish, params: { id: published_edition, lock_version: published_edition.lock_version, unpublishing: unpublish_params }
    assert_response :success
    assert_template :confirm_unpublish
    assert_nil flash[:alert]
    assert_equal "Alternative url must be provided to redirect the document", assigns(:unpublishing).errors.full_messages.to_sentence
    assert published_edition.reload.published?
  end

  test "unpublish responds with 422 if missing a lock version" do
    login_as create(:managing_editor)
    post :unpublish, params: { id: published_edition }

    assert_response :unprocessable_content
    assert_equal "All workflow actions require a lock version", response.body
  end

  test "should prevent access to inaccessible editions" do
    protected_edition = create(:draft_publication, :access_limited_by_organisations)

    post :submit, params: { id: protected_edition.id }
    assert_response :forbidden

    post :approve_retrospectively, params: { id: protected_edition.id }
    assert_response :forbidden

    post :reject, params: { id: protected_edition.id }
    assert_response :forbidden

    post :publish, params: { id: protected_edition.id }
    assert_response :forbidden

    post :unpublish, params: { id: protected_edition.id }
    assert_response :forbidden

    post :schedule, params: { id: protected_edition.id }
    assert_response :forbidden

    post :unschedule, params: { id: protected_edition.id }
    assert_response :forbidden
  end

  test "historic content unpublishers can confirm the unpublishing" do
    login_as(create(:historic_content_unpublisher))
    edition = historic_edition
    get :confirm_unpublish, params: { id: edition.id, lock_version: edition.lock_version }

    assert_response :success
    assert_template :confirm_unpublish
    assert_equal edition, assigns(:edition)
  end

  test "historic content unpublishers can unpublish" do
    login_as create(:historic_content_unpublisher)
    unpublish_params = {
      unpublishing_reason_id: UnpublishingReason::PublishedInError.id,
      explanation: "test reason",
    }
    post :unpublish, params: { id: historic_edition.id, lock_version: historic_edition.lock_version, unpublishing: unpublish_params }

    assert_response :redirect
    assert_equal "This document has been unpublished and will no longer appear on the public website", flash[:notice]
    assert_equal "test reason", historic_edition.reload.unpublishing.explanation
  end

  test "publish redirects a child edition to its parent" do
    parent_edition = create(:published_standard_edition)
    child_edition = child_of(parent_edition, create(:submitted_standard_edition))

    post :publish, params: { id: child_edition, lock_version: child_edition.lock_version }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

  test "POST #force_publish redirects a child edition to its parent" do
    parent_edition = create(:published_standard_edition)
    child_edition = child_of(parent_edition, create(:draft_standard_edition))

    post :force_publish, params: { id: child_edition, lock_version: child_edition.lock_version, reason: "urgent" }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

  test "schedule redirects a child edition to its parent" do
    parent_edition = create(:published_standard_edition)
    child_edition = child_of(parent_edition, create(:submitted_standard_edition, scheduled_publication: 1.day.from_now))

    post :schedule, params: { id: child_edition, lock_version: child_edition.lock_version }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

  test "POST :force_schedule redirects a child edition to its parent" do
    parent_edition = create(:published_standard_edition)
    child_edition = child_of(parent_edition, create(:draft_standard_edition, scheduled_publication: 1.day.from_now))

    post :force_schedule, params: { id: child_edition, lock_version: child_edition.lock_version }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

  test "unschedule redirects a child edition to its parent" do
    parent_edition = create(:published_standard_edition)
    child_edition = child_of(parent_edition, create(:scheduled_standard_edition))

    post :unschedule, params: { id: child_edition, lock_version: child_edition.lock_version }

    assert_redirected_to admin_standard_edition_path(parent_edition)
  end

private

  def child_of(parent_edition, child_edition)
    ConfigurableDocumentType.setup_test_types(build_configurable_document_type("test_type", {
      "settings" => { "allowed_child_document_types" => [{ "document_type" => "test_type" }] },
    }))
    ParentChildRelationship.new(parent_edition:, child_document: child_edition.document).save!(validate: false)
    child_edition
  end

  def submitted_edition(options = {})
    @submitted_edition ||= create(:submitted_publication, options)
  end

  def draft_edition
    @draft_edition ||= create(:draft_publication)
  end

  def published_edition(options = {})
    @published_edition ||= create(:published_publication, options)
  end

  def withdrawn_edition
    @withdrawn_edition ||= create(:withdrawn_publication, major_change_published_at: Time.zone.now)
  end

  def historic_edition
    previous_government = create(:previous_government)
    create(:current_government)
    @historic_edition ||= create(:published_publication, { political: true, first_published_at: previous_government.start_date, government_id: previous_government.id })
  end
end
