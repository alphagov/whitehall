require "test_helper"

class Admin::AccessibilityStatementControllerTest < ActionController::TestCase
  view_test "should render the Accessibility Statement index page" do
    get :index

    assert_response :success
    assert_select "h1.govuk-heading-xl", text: "Accessibility statement"
  end
end
