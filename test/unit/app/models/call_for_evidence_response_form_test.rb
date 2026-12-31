require "test_helper"

class CallForEvidenceResponseFormTest < ActiveSupport::TestCase
  setup do
    CallForEvidenceResponseFormData.any_instance.stubs(:auth_bypass_ids).returns(["auth bypass id"])
  end

  test "should be invalid without a title" do
    form = build(:call_for_evidence_response_form, title: nil)
    assert_not form.valid?
  end

  test "should be invalid without call_for_evidence_response_form_data" do
    call_for_evidence = build(:call_for_evidence_response_form, call_for_evidence_response_form_data: nil)
    assert_not call_for_evidence.valid?
  end

  test "does not destroy response form data when other response forms are associated with it" do
    call_for_evidence_response_form = create(:call_for_evidence_response_form)
    call_for_evidence_response_form_data = call_for_evidence_response_form.call_for_evidence_response_form_data
    _other_call_for_evidence_response_form = create(:call_for_evidence_response_form, call_for_evidence_response_form_data:)

    call_for_evidence_response_form_data.expects(:destroy).never
    call_for_evidence_response_form.destroy!
  end

  test "destroys response form data when no other response forms are associated with it" do
    call_for_evidence_response_form = create(:call_for_evidence_response_form)
    call_for_evidence_response_form_data = call_for_evidence_response_form.call_for_evidence_response_form_data

    call_for_evidence_response_form_data.expects(:destroy!)
    call_for_evidence_response_form.destroy!
  end

  test "#attachable returns the parent consultation" do
    call_for_evidence = build(:call_for_evidence)
    call_for_evidence_participation = build(:call_for_evidence_participation, call_for_evidence:)
    call_for_evidence_response_form = build_stubbed(:call_for_evidence_response_form, call_for_evidence_participation:)

    assert_equal call_for_evidence, call_for_evidence_response_form.attachable
  end

  test "#attachable returns nil when there is no participation" do
    call_for_evidence_response_form = build_stubbed(:call_for_evidence_response_form, call_for_evidence_participation: nil)

    assert_nil call_for_evidence_response_form.attachable
  end

  test "#deleted? returns false" do
    assert_not build(:call_for_evidence_response_form).deleted?
  end

  test "#attachable resolves to the newest edition when the response form is shared across editions" do
    published_call_for_evidence = create(:published_call_for_evidence)
    old_participation = create(:call_for_evidence_participation, call_for_evidence: published_call_for_evidence)
    response_form = build(:call_for_evidence_response_form, call_for_evidence_participation: nil)
    old_participation.update!(call_for_evidence_response_form: response_form)

    draft_call_for_evidence = published_call_for_evidence.create_draft(build_stubbed(:gds_editor))
    draft_call_for_evidence.reload

    response_form.reload

    assert_equal draft_call_for_evidence, response_form.attachable
  end
end
