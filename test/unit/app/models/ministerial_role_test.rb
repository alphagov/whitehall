require "test_helper"

class MinisterialRoleTest < ActiveSupport::TestCase
  enable_publishes_to_publishing_api

  test "should set a slug from the ministerial role name" do
    role = create(:ministerial_role, name: "Prime Minister, Cabinet Office")
    assert_equal "prime-minister-cabinet-office", role.slug
  end

  test "should not change the slug when the name is changed" do
    role = create(:ministerial_role, name: "Prime Minister, Cabinet Office")
    role.update!(name: "Prime Minister")
    assert_equal "prime-minister-cabinet-office", role.slug
  end

  test "should be able to get published speeches associated with the current appointee" do
    appointment = create(
      :ministerial_role_appointment,
      started_at: 1.day.ago,
      ended_at: nil,
    )
    create(:published_speech, role_appointment: appointment)
    create(:speech, :withdrawn, role_appointment: appointment)
    create(:draft_speech, role_appointment: appointment)

    assert appointment.role.published_speeches.all?(&:published?)
    assert_equal 1, appointment.role.published_speeches.count
  end

  test "published_speeches should not return speeches from previous appointees" do
    appointment = create(
      :ministerial_role_appointment,
      started_at: 2.days.ago,
      ended_at: 1.day.ago,
    )
    create(:published_speech, role_appointment: appointment)

    assert_equal 1, appointment.role.published_speeches.count
  end

  test "should not be destroyable when it is responsible for editions" do
    ministerial_role = create(:ministerial_role)
    create(:role_appointment, role: ministerial_role, editions: [create(:edition)])
    assert_not ministerial_role.destroyable?
    assert_equal false, ministerial_role.destroy
  end

  test "should be destroyable when it has no appointments, organisations or editions" do
    ministerial_role = create(:ministerial_role_without_organisation, role_appointments: [], organisations: [])
    assert ministerial_role.destroyable?
    assert ministerial_role.destroy
  end

  test "can never be a permanent secretary" do
    ministerial_role = build(:ministerial_role)
    assert_not ministerial_role.permanent_secretary?
  end

  test "can never be a chief of the defence staff" do
    ministerial_role = build(:ministerial_role)
    assert_not ministerial_role.chief_of_the_defence_staff?
  end

  test "#current_person_name should return the role name when vacant" do
    role = create(:ministerial_role, name: "Minister of Importance", people: [])
    assert_equal "Minister of Importance", role.current_person_name
  end

  test "should send the ministers index pages to publishing api when a ministerial role is updated" do
    role = create(:ministerial_role)
    create(:ministerial_role_appointment, role:)

    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::HowGovernmentWorksPresenter)
    PresentPageToPublishingApi.any_instance.expects(:patch_links).with(PublishingApi::MinistersIndexPresenter)

    Sidekiq::Testing.inline! do
      role.update(name: "New name")
    end
  end

  test "does not patch the ministers index page when a ministerial role update is rolled back before commit" do
    role = create(:ministerial_role)

    PatchLinksPublishingApiJob.expects(:perform_async).never

    ActiveRecord::Base.transaction do
      role.update!(name: "New name")
      raise ActiveRecord::Rollback
    end
  end

  test "does not send the ministerial index pages to publishing api when a non-ministerial role is updated" do
    role = create(:non_ministerial_role_without_organisations)
    create(:role_appointment, role:)

    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::HowGovernmentWorksPresenter).never
    PresentPageToPublishingApi.any_instance.expects(:publish).with(PublishingApi::MinistersIndexPresenter).never

    Sidekiq::Testing.inline! do
      role.update(name: "New name")
    end
  end

  test ".ministerial_roles_with_current_appointments only returns roles with active appointments" do
    person = create(:person, forename: "Tony")
    minister1 = create(:ministerial_role, name: "Non-Executive Director", cabinet_member: true, seniority: 1)
    minister2 = create(:ministerial_role, name: "Prime Minister", cabinet_member: true, seniority: 0)
    minister3 = create(:ministerial_role, name: "Prime Minister", cabinet_member: true, seniority: 0)
    create(:role_appointment, role: minister1, person:)
    create(:role_appointment, role: minister2, person:)
    create(:role_appointment, :ended, role: minister3, person:)

    assert_equal MinisterialRole.ministerial_roles_with_current_appointments, [minister2, minister1]
  end
end
