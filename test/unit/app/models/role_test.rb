require "test_helper"

class RoleTest < ActiveSupport::TestCase
  extend Minitest::Spec::DSL

  should_protect_against_xss_and_content_attacks_on :role, :responsibilities

  %w[name responsibilities].each do |column_name|
    # These tests ensure that we're excluding the name and responsibilities columns from `Role.columns`.
    # You can safely remove the test, and Role.columns, once it's been deployed and we've subsequently removed
    # these columns for real.
    test "#columns excludes #{column_name} so that we can safely remove it from role in a future migration" do
      assert_not Role.columns.map(&:name).include?(column_name)
    end
  end

  test "should be invalid without a name" do
    role = build(:role, name: nil)
    assert_not role.valid?
  end

  test "should return the role and organisation name" do
    role = build_stubbed(
      :role,
      name: "Treasury secretary",
      people: [],
      organisations: [build_stubbed(:organisation, name: "Department of Health")],
    )
    assert_equal "Treasury secretary, Department of Health", role.to_s
  end

  test "should return the role and all organisation names" do
    role = build_stubbed(
      :role,
      name: "Treasury secretary",
      people: [],
      organisations: [
        build_stubbed(:organisation, name: "Department of Health"),
        build_stubbed(:organisation, name: "Department for Education"),
      ],
    )
    assert_equal "Treasury secretary, Department of Health and Department for Education", role.to_s
  end

  test "should return the role name when organisations are missing" do
    role = build_stubbed(:role_without_organisations, name: "Treasury secretary", people: [], organisations: [])
    assert_equal "Treasury secretary", role.to_s
  end

  test "the ordering on organisation roles defaults to the end of the list" do
    organisation1 = create(:organisation)
    organisation2 = create(:organisation)
    role1 = create(:role, organisations: [organisation1, organisation2])
    role2 = create(:role, organisations: [organisation2])
    role3 = create(:role, organisations: [organisation1])
    role4 = create(:role, organisations: [organisation1])

    assert_equal [role1, role3, role4], organisation1.roles
    assert_equal [role1, role2], organisation2.roles

    assert_equal [0, 1, 2], organisation1.organisation_roles.pluck(:ordering)
    assert_equal [0, 1], organisation2.organisation_roles.pluck(:ordering)
  end

  test "should be able to get the current person" do
    bob = create(:person, forename: "Bob")
    role = create(:role)
    create(:role_appointment, role:, person: bob)
    assert_equal bob, role.current_person
  end

  test "should be able to get previous appointments" do
    role = create(:role)
    create(:role_appointment, role:, person: create(:person, forename: "Bob"), started_at: 1.day.ago, ended_at: nil)
    previous = create(:role_appointment, role:, person: create(:person, forename: "Jane"), started_at: 2.days.ago, ended_at: 1.day.ago)
    assert_equal [previous], role.previous_appointments
  end

  test "should return the person's name" do
    bob = create(:person, forename: "Bob")
    role = create(:role)
    create(:role_appointment, role:, person: bob)
    assert_equal "Bob", role.current_person_name
  end

  test "should return the person's surname" do
    bob = create(:person, forename: "Bob", surname: "Smith")
    role = create(:role)
    create(:role_appointment, role:, person: bob)
    assert_equal "Smith", role.current_person_surname
  end

  test "should indicate that the role is vacant" do
    role = build_stubbed(:board_member_role, people: [])
    assert_equal "No one is assigned to this role", role.current_person_name
  end

  test "can return the set of current appointees in alphabetical order by surname" do
    charlie_parker = create(:person, forename: "Charlie", surname: "Parker")
    alphonse_ziller = create(:person, forename: "Alphonse", surname: "Ziller")
    boris_swingler = create(:person, forename: "Boris", surname: "Swingler")

    parker = create(:role)
    ziller = create(:role)
    swingler = create(:role)

    create(:role_appointment, role: parker, person: charlie_parker)
    create(:role_appointment, role: ziller, person: alphonse_ziller)
    create(:role_appointment, role: swingler, person: boris_swingler)

    assert_equal [parker, swingler, ziller], Role.alphabetical_by_person
  end

  test "should set a slug from the name" do
    role = create(:role, name: "Prime Minister")
    assert_equal "prime-minister", role.slug
  end

  test "should not change the slug when the name is changed" do
    role = create(:role, name: "Prime Minister")
    role.update!(name: "Chancellor of the Exchequer")
    assert_equal "prime-minister", role.slug
  end

  test "should not include apostrophes in slug" do
    role = create(:role, name: "Bob's bike")
    assert_equal "bobs-bike", role.slug
  end

  test "should not be destroyable when it has appointments" do
    role = build(:role, :occupied)
    assert_not role.destroyable?
    assert_equal false, role.destroy
  end

  test "should not be destroyable when it has organisations" do
    role = build(:role, organisations: [build(:organisation)])
    assert_not role.destroyable?
    assert_equal false, role.destroy
  end

  test "should not be destroyable when it has worldwide organisations" do
    role = build(:role_without_organisations, worldwide_organisations: [build(:worldwide_organisation)])
    assert_not role.destroyable?
    assert_equal false, role.destroy
  end

  test "should be destroyable when it has no appointments, organisations or woridwide organisations" do
    role = build(:role_without_organisations, role_appointments: [], organisations: [], worldwide_organisations: [])
    assert role.destroyable?
    assert role.destroy
  end

  test "should have seniority 100 to sort after cabinet roles" do
    role = build(:role)
    assert_equal 100, role.seniority
  end

  test "should have a payment type" do
    role = build_stubbed(:role, role_payment_type_id: 1)
    assert_equal RolePaymentType.find_by_id(1), role.role_payment_type
  end

  test "should have a attendance type" do
    role = build_stubbed(:role, attends_cabinet_type_id: 1)
    assert_equal RoleAttendsCabinetType.find_by_id(1), role.attends_cabinet_type
  end

  test "footnotes should display only payment when option not set" do
    role = build_stubbed(:role, attends_cabinet_type_id: 2, role_payment_type_id: 1)
    footnote = role.role_payment_type.name
    assert_equal footnote, role.footnotes
  end

  test "footnotes should only display cabinet when option true" do
    role = build_stubbed(:role, attends_cabinet_type_id: 2, role_payment_type_id: 1)
    footnote = "#{role.attends_cabinet_type.name}. #{role.role_payment_type.name}"
    assert_equal footnote, role.footnotes(including_cabinet: true)
  end

  test "should be able to scope roles by whips" do
    role1 = create(:role, whip_organisation_id: 1)
    _role2 = create(:role)
    assert_equal [role1], Role.whip
  end

  test "should be able to scope roles by cabinet attendance" do
    role1 = create(:role, attends_cabinet_type_id: 1)
    _role2 = create(:role)
    assert_equal [role1], Role.also_attends_cabinet
  end

  test "should be able to scope roles by whether they are occupied" do
    occupied = create(:role, :occupied)
    vacant = create(:role, :vacant)

    assert_includes Role.occupied, occupied
    assert_not_includes Role.occupied, vacant
  end

  test "has removeable translations" do
    stub_any_publishing_api_call
    role = create(:role, translated_into: %i[fr es])
    role.remove_translations_for(:fr)
    assert_not role.translated_locales.include?(:fr)
    assert role.translated_locales.include?(:es)
  end

  test "#historic_param maps the role to the appropriate historic role url parameter" do
    pm_role = create(:ministerial_role, name: "Prime Minister")
    assert_equal "past-prime-ministers", pm_role.historic_param

    chancellor_role = create(:ministerial_role, name: "Chancellor of the Exchequer")
    assert_equal "past-chancellors", chancellor_role.historic_param

    assert_nil build_stubbed(:role, name: "Another role").historic_param
  end

  test "republishes an organisation when a role is linked or unlinked" do
    stub_any_publishing_api_call
    organisation = create(:organisation)
    role = create(:role_without_organisations)

    Whitehall::PublishingApi.expects(:republish_async).with(organisation).twice

    role.update!(organisations: [organisation])
    role.update!(organisations: [])
  end

  test "does not republish associated content to publishing api when a role create is rolled back before commit" do
    organisation = build_stubbed(:organisation)

    Whitehall::PublishingApi.expects(:republish_async).never

    ActiveRecord::Base.transaction do
      build_stubbed(:role, organisations: [organisation])
      raise ActiveRecord::Rollback
    end
  end

  test "republishes a worldwide organisation when a role is updated" do
    worldwide_organisation = create(:worldwide_organisation)
    role = create(:role_without_organisations)
    create(:edition_role, role:, edition: worldwide_organisation)
    role.reload

    PublishingApiDocumentRepublishingJob.expects(:perform_async).with(worldwide_organisation.document_id, false)

    role.update!(name: "New role name")
  end

  test "doesn't republish a worldwide organisation when a role is updated if the worldwide org is deleted" do
    worldwide_organisation = build_stubbed(:worldwide_organisation, :deleted)
    role = create(:role_without_organisations)
    build(:edition_role, role:, edition: worldwide_organisation)

    PublishingApiDocumentRepublishingJob.expects(:perform_async).with(worldwide_organisation.document_id, false).never

    role.update!(name: "New role name")
  end

  context "for a ministerial role" do
    let(:role) { create(:ministerial_role, name: "Prime Minister, Cabinet Office") }

    test "public_path returns the correct path for ministerial role" do
      assert_equal "/government/ministers/prime-minister-cabinet-office", role.public_path
    end

    test "public_path returns the correct path with options" do
      assert_equal "/government/ministers/prime-minister-cabinet-office?cachebust=123", role.public_path(cachebust: "123")
    end

    test "public_url returns the correct path for a Ministerial role" do
      assert_equal "https://www.test.gov.uk/government/ministers/prime-minister-cabinet-office", role.public_url
    end

    test "public_url returns the correct path for a Ministerial Role with options" do
      assert_equal "https://www.test.gov.uk/government/ministers/prime-minister-cabinet-office?cachebust=123", role.public_url(cachebust: "123")
    end
  end

  context "for a non-ministerial role" do
    let(:role) { build_stubbed(:board_member_role) }

    test "public_path returns `nil``" do
      assert_nil role.public_path
    end

    test "public_url returns `nil`" do
      assert_nil role.public_url
    end
  end
end
