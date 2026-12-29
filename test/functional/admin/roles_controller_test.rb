require "test_helper"

class Admin::RolesControllerTest < ActionController::TestCase
  enable_publishes_to_publishing_api

  setup do
    login_as(:gds_editor)
  end

  should_be_an_admin_controller

  view_test "index should display a list of roles" do
    org_one = create(:organisation, name: "org-one")
    org_two = create(:organisation, name: "org-two")
    person = create(:person, forename: "person-name")
    ministerial_role = create(:ministerial_role, name: "ministerial-role", cabinet_member: true, organisations: [org_one, org_two])
    create(:role_appointment, role: ministerial_role, person:)
    create(:board_member_role, name: "management-role", permanent_secretary: true, organisations: [org_one])
    create(:military_role, name: "military-role", organisations: [org_two])
    create(:chief_professional_officer_role, name: "chief-professional-officer-role", organisations: [org_one])
    get :index

    assert_select ".govuk-table__body" do
      assert_select "tr:nth-child(1)" do
        assert_select "td:nth-child(1).govuk-table__cell", "ministerial-role"
        assert_select "td:nth-child(2).govuk-table__cell", "org-one and org-two"
        assert_select "td:nth-child(3).govuk-table__cell", "person-name"
      end
      assert_select "tr:nth-child(2)" do
        assert_select "td:nth-child(1).govuk-table__cell", "chief-professional-officer-role"
        assert_select "td:nth-child(2).govuk-table__cell", "org-one"
        assert_select "td:nth-child(3).govuk-table__cell", "Vacant"
      end
      assert_select "tr:nth-child(3)" do
        assert_select "td:nth-child(1).govuk-table__cell", "management-role"
        assert_select "td:nth-child(2).govuk-table__cell", "org-one"
        assert_select "td:nth-child(3).govuk-table__cell", "Vacant"
      end
      assert_select "tr:nth-child(4)" do
        assert_select "td:nth-child(1).govuk-table__cell", "military-role"
        assert_select "td:nth-child(2).govuk-table__cell", "org-two"
        assert_select "td:nth-child(3).govuk-table__cell", "Vacant"
      end
    end
  end

  test "index should order roles by organisation names versus role name" do
    org_a = create(:organisation, name: "A")
    org_c = create(:organisation, name: "C")
    org_b = create(:organisation, name: "B")
    role_a = create(:ministerial_role, name: "name", organisations: [org_a])
    role_c = create(:ministerial_role, name: "name", organisations: [org_c])
    role_b = create(:ministerial_role, name: "name", organisations: [org_b])

    get :index

    assert_equal [role_a, role_b, role_c], assigns(:roles)
  end

  test "index should order roles by organisation names versus role type" do
    org_a = create(:organisation, name: "A")
    org_c = create(:organisation, name: "C")
    org_b = create(:organisation, name: "B")
    ministerial_role_a = create(:ministerial_role, name: "name", organisations: [org_a])
    ministerial_role_c = create(:ministerial_role, name: "name", organisations: [org_c])
    board_member_role = create(:board_member_role, name: "name", organisations: [org_b])

    get :index

    assert_equal [ministerial_role_a, board_member_role, ministerial_role_c], assigns(:roles)
  end

  test "index should order roles by role type (ministers first) versus role name" do
    org = create(:organisation)
    ministerial_role_b = create(:ministerial_role, name: "B", organisations: [org])
    board_member_role = create(:board_member_role, name: "A", organisations: [org])
    ministerial_role_a = create(:ministerial_role, name: "A", organisations: [org])

    get :index

    assert_equal [ministerial_role_a, ministerial_role_b, board_member_role], assigns(:roles)
  end

  test "index should order roles by role type with ministers first versus role permanent secretary status" do
    org = create(:organisation)
    ministerial_role = create(:ministerial_role, name: "name", organisations: [org])
    board_member_role_b = create(:board_member_role, name: "name", organisations: [org], permanent_secretary: false)
    board_member_role_a = create(:board_member_role, name: "name", organisations: [org], permanent_secretary: true)

    get :index

    assert_equal [ministerial_role, board_member_role_a, board_member_role_b], assigns(:roles)
  end

  test "index should order roles by permanent secretary status versus role name" do
    org = create(:organisation)
    permanent_secretary_role_b = create(:board_member_role, name: "B", organisations: [org], permanent_secretary: true)
    non_permanent_secretary_role = create(:board_member_role, name: "A", organisations: [org], permanent_secretary: false)
    permanent_secretary_role_a = create(:board_member_role, name: "A", organisations: [org], permanent_secretary: true)

    get :index

    assert_equal [permanent_secretary_role_a, permanent_secretary_role_b, non_permanent_secretary_role], assigns(:roles)
  end

  test "index should order roles by name all other things being equal" do
    org = create(:organisation)
    role_a = create(:board_member_role, name: "A", organisations: [org])
    role_c = create(:board_member_role, name: "C", organisations: [org])
    role_b = create(:board_member_role, name: "B", organisations: [org])

    get :index

    assert_equal [role_a, role_b, role_c], assigns(:roles)
  end

  view_test "index should display a link to create a new role" do
    get :index
    assert_select "a[href='#{new_admin_role_path}']"
  end

  view_test "index should display links to edit an existing role" do
    # Roles are ordered by organisation name, so give the organisations explicit,
    # alphabetically-ordered names rather than relying on factory-sequenced ones
    # (which don't sort predictably once the sequence reaches double digits).
    role_one = create(:board_member_role, organisations: [create(:organisation, name: "Organisation A")])
    role_two = create(:military_role, organisations: [create(:organisation, name: "Organisation B")])

    get :index

    assert_select ".govuk-table__body" do
      assert_select "tr:nth-child(1)" do
        assert_select "a[href='#{edit_admin_role_path(role_one)}']"
      end
      assert_select "tr:nth-child(2)" do
        assert_select "a[href='#{edit_admin_role_path(role_two)}']"
      end
    end
  end

  view_test "index should display link to manage translations for worldwide roles" do
    role = create(:ministerial_role)
    get :index

    assert_select ".govuk-table__body" do
      assert_select "tr:nth-child(1)" do
        assert_select "a[href=?]", admin_role_translations_path(role), text: "Manage #{role.name}"
      end
    end
  end

  view_test "provides delete link for destroyable roles" do
    destroyable_role = create(:role_without_organisations)
    edition = create(:edition)
    indestructable_role = create(:ministerial_role)
    create(:role_appointment, editions: [edition])

    get :index

    assert_select ".govuk-table__body" do
      assert_select "tr:nth-child(1)" do
        assert_select "a[href=?]", confirm_destroy_admin_role_path(destroyable_role), text: "Delete #{destroyable_role.name}"
      end
      assert_select "tr:nth-child(2)" do
        refute_select "a[href=?]", confirm_destroy_admin_role_path(indestructable_role), text: "Delete #{destroyable_role.name}"
      end
    end
  end

  view_test "new should display form for creating a new role" do
    create(:organisation)

    get :new

    assert_select "form[action='#{admin_roles_path}']" do
      assert_select "input[name='role[name]'][type='text']"
      assert_select "select[name='role[role_type]']"
      assert_select "select[name*='role[organisation_ids]']"
      assert_select "button[type='submit']"
    end
  end

  test "create should create a new ministerial role with a content_id" do
    org_one = create(:organisation)
    org_two = create(:organisation)

    post :create,
         params: {
           role: attributes_for(
             :ministerial_role,
             name: "role-name",
             role_type: "minister",
             organisation_ids: [org_one.id, org_two.id],
           ),
         }

    assert role = MinisterialRole.last
    assert_equal "role-name", role.name
    assert_equal [org_one, org_two], role.organisations
    assert_not_nil role.content_id
  end

  test "create should create a new board level manager role" do
    post :create,
         params: {
           role: attributes_for(
             :board_member_role,
             role_type: "board_level_manager",
           ),
         }

    assert BoardMemberRole.last
  end

  test "create should create a new military role" do
    post :create,
         params: {
           role: attributes_for(
             :military_role,
             role_type: "chief_of_staff",
           ),
         }

    assert MilitaryRole.last
  end

  test "create should create a new special representative role" do
    post :create,
         params: {
           role: attributes_for(
             :special_representative_role,
             role_type: "special_representative",
           ),
         }

    assert SpecialRepresentativeRole.last
  end

  test "create should create a new chief professional officer role" do
    post :create,
         params: {
           role: attributes_for(
             :chief_professional_officer_role,
             role_type: "chief_professional_officer",
           ),
         }

    assert ChiefProfessionalOfficerRole.last
  end

  test "create redirects to the index on success" do
    post :create, params: { role: attributes_for(:role) }

    assert_redirected_to admin_roles_path
  end

  test "create should inform the user when a role is created successfully" do
    post :create, params: { role: attributes_for(:role, name: "role-name") }

    assert_equal %("role-name" created.), flash[:notice]
  end

  view_test "create with invalid data should display errors" do
    post :create, params: { role: attributes_for(:role, name: nil) }

    assert_select ".govuk-error-summary"
  end

  test "create is forbidden for writers, for ministerial roles" do
    login_as :writer

    post :create,
         params: {
           role: attributes_for(
             :ministerial_role,
             name: "role-name",
             role_type: "minister",
           ),
         }

    assert_response :forbidden
  end

  test "create works for writers, for non-ministerial roles" do
    login_as :writer

    post :create,
         params: {
           role: attributes_for(
             :board_member_role,
             name: "role-name",
             role_type: "board_level_manager",
           ),
         }

    assert role = BoardMemberRole.last
    assert_equal "role-name", role.name
  end

  view_test "edit should display form for updating an existing role" do
    org = create(:organisation, name: "org-name")
    role = create(:board_member_role, name: "role-name", permanent_secretary: true, organisations: [org])

    get :edit, params: { id: role }

    assert_select "form[action='#{admin_role_path(role)}']" do
      assert_select "input[name='role[name]'][value='role-name']"
      assert_select "select[name='role[role_type]']" do
        assert_select "option[selected='selected'][value='permanent_secretary']"
      end
      assert_select "select[name*='role[organisation_ids]']" do
        assert_select "option[selected='selected']", text: "org-name"
      end
      assert_select "button[type='submit']"
    end
  end

  test "update should modify existing role" do
    org_one = create(:organisation)
    org_two = create(:organisation)
    role = create(:ministerial_role, name: "role-name", cabinet_member: false, permanent_secretary: false, organisations: [org_one])

    put :update,
        params: { id: role,
                  role: {
                    name: "new-name",
                    role_type: "permanent_secretary",
                    organisation_ids: [org_two.id],
                  } }

    role = Role.find(role.id)
    assert_equal BoardMemberRole, role.class
    assert_equal "new-name", role.name
    assert role.permanent_secretary?
    assert_equal [org_two], role.organisations
  end

  test "update publishes the role as its new type when the type changes" do
    stub_any_publishing_api_call
    role = create(:ministerial_role, name: "role-name")

    Whitehall::PublishingApi.expects(:publish).with(instance_of(BoardMemberRole))

    put :update,
        params: { id: role,
                  role: {
                    name: "role-name",
                    role_type: "permanent_secretary",
                  } }
  end

  test "update publishes the role with its existing type when the type is unchanged" do
    stub_any_publishing_api_call
    role = create(:board_member_role, name: "role-name", permanent_secretary: true)

    Whitehall::PublishingApi.expects(:publish).with(instance_of(BoardMemberRole))

    put :update,
        params: { id: role,
                  role: {
                    name: "new-name",
                    role_type: "permanent_secretary",
                  } }
  end

  view_test "update with an unrecognised role type displays an error" do
    stub_any_publishing_api_call
    role = create(:ministerial_role, name: "role-name")

    put :update,
        params: { id: role,
                  role: {
                    name: "role-name",
                    role_type: "not-a-real-role-type",
                  } }

    assert_select ".govuk-error-summary"
    assert_equal MinisterialRole, Role.find(role.id).class
  end

  test "update redirects to the index on success" do
    role = create(:role)

    put :update, params: { id: role, role: attributes_for(:role) }

    assert_redirected_to admin_roles_path
  end

  test "update should inform the user when a role is updated successfully" do
    role = create(:role)

    put :update, params: { id: role, role: attributes_for(:role, name: "role-name") }

    assert_equal %("role-name" updated.), flash[:notice]
  end

  view_test "update with invalid data should display errors" do
    role = create(:role)

    put :update, params: { id: role, role: attributes_for(:role, name: nil) }

    assert_select ".govuk-error-summary"
  end

  test "edit is forbidden for writers, for ministerial roles" do
    role = create(:ministerial_role)

    login_as :writer
    get :edit, params: { id: role }

    assert_response :forbidden
  end

  test "edit works for writers, for non-ministerial roles" do
    role = create(:board_member_role)

    login_as :writer
    get :edit, params: { id: role }

    assert_response :success
  end

  test "update is forbidden for writers, for ministerial roles" do
    role = create(:ministerial_role, name: "role-name")

    login_as :writer
    put :update, params: { id: role, role: { name: "new-name", role_type: "minister" } }

    assert_response :forbidden
  end

  test "update is forbidden for writers changing a non-ministerial role to a ministerial type" do
    role = create(:board_member_role, name: "role-name")

    login_as :writer
    put :update, params: { id: role, role: { name: "new-name", role_type: "minister" } }

    assert_response :forbidden
    assert_equal BoardMemberRole, Role.find(role.id).class
  end

  test "update works for writers, for non-ministerial roles" do
    role = create(:board_member_role, name: "role-name")

    login_as :writer
    put :update, params: { id: role, role: { name: "new-name", role_type: "board_level_manager" } }

    assert_redirected_to admin_roles_path
    assert_equal "new-name", role.reload.name
  end

  view_test "confirm_destroy should display form for deleting an existing role" do
    role = create(:role_without_organisations, name: "Prime Minister")

    get :confirm_destroy, params: { id: role }

    assert_select "form[action='#{admin_role_path(role)}']" do
      assert_select "button[type='submit']", "Delete"
      assert_select "a[href=?]", "/government/admin/roles", "Cancel"
    end
  end

  test "should be able to destroy a destroyable role" do
    role = create(:role_without_organisations, name: "Prime Minister")

    delete :destroy, params: { id: role.id }

    assert_redirected_to admin_roles_path
    assert_not Role.find_by(id: role.id)
    assert_equal %("Prime Minister" destroyed.), flash[:notice]
  end

  test "destroying an indestructible role" do
    role = create(:role)
    create(:role_appointment, role:)

    delete :destroy, params: { id: role.id }

    assert_redirected_to admin_roles_path
    assert Role.find_by(id: role.id)
    assert_equal "Cannot destroy a role with appointments, organisations, or documents", flash[:alert]
  end

  test "destroy works for GDS editors" do
    role = create(:role)

    login_as :gds_editor
    delete :destroy, params: { id: role.id }

    assert_redirected_to admin_roles_path
  end

  test "destroy is forbidden for writers" do
    role = create(:role)

    login_as :writer
    delete :destroy, params: { id: role.id }

    assert_response :forbidden
  end
end
