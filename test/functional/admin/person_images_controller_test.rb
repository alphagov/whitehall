require "test_helper"

class Admin::PersonImagesControllerTest < ActionController::TestCase
  setup do
    login_as :writer
    @person = create(:person, :with_image, forename: "John", surname: "Smith")
  end

  should_be_an_admin_controller

  view_test "GET :confirm_destroy asks for confirmation" do
    get :confirm_destroy, params: { person_id: @person }

    assert_response :success
    assert_select "form[action='#{admin_person_image_path(@person)}']" do
      assert_select "button", text: "Delete image"
    end
    assert_select "a[href='#{edit_admin_person_path(@person)}']", text: "Cancel"
  end

  test "GET :confirm_destroy redirects to the edit page when the person has no image" do
    person = create(:person)

    get :confirm_destroy, params: { person_id: person }

    assert_redirected_to edit_admin_person_path(person)
  end

  test "DELETE :destroy removes the image and republishes the person" do
    Whitehall::PublishingApi.expects(:republish_async).with(@person)

    delete :destroy, params: { person_id: @person }

    assert_nil @person.reload.image
    assert_redirected_to admin_person_path(@person)
    assert_equal "Image deleted for John Smith", flash[:notice]
  end

  test "DELETE :destroy deletes every image size from Asset Manager" do
    @person.image.assets.each do |asset|
      AssetManagerDeleteAssetJob.expects(:perform_async).with(asset.asset_manager_id)
    end

    delete :destroy, params: { person_id: @person }
  end
end
