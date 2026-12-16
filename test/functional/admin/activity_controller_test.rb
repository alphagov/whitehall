require "test_helper"

class Admin::ActivityControllerTest < ActionController::TestCase
  should_be_an_admin_controller

  test "GET :index is forbidden to users who are not GDS Admins" do
    login_as :gds_editor

    get :index

    assert_response :forbidden
  end

  view_test "GET :index lists activity for GDS Admins, linking to the edition" do
    admin = login_as :gds_admin
    edition = create(:draft_edition)
    create(:editorial_remark, edition:, author: admin, body: "Looks good")

    get :index

    assert_response :success
    assert_select ".govuk-table__row", text: /#{admin.email}.*Added editorial remark.*#{edition.title}/m
    assert_select "a[href='#{@controller.helpers.admin_edition_path(edition)}']", text: edition.title
  end

  view_test "GET :index identifies users by email address, without linking to them" do
    admin = login_as :gds_admin
    edition = create(:draft_edition)
    create(:editorial_remark, edition:, author: admin)

    get :index

    assert_select ".govuk-table__cell", text: admin.email
    assert_select ".govuk-table__cell", text: admin.name, count: 0
    assert_select ".govuk-table__cell a", text: admin.email, count: 0
  end

  view_test "GET :index redacts access-limited editions, but still links to them" do
    admin = login_as :gds_admin
    edition = create(:protected_edition, title: "A very sensitive title")
    create(:editorial_remark, edition:, author: admin)

    get :index

    assert_select "a[href='#{@controller.helpers.admin_edition_path(edition)}']", text: "Access-limited edition ##{edition.id}"
    assert_select "body", text: /A very sensitive title/, count: 0
  end

  view_test "GET :index filters by the email address of a user" do
    login_as :gds_admin
    edition = create(:draft_edition)
    wanted = create(:user, email: "wanted@example.com")
    unwanted = create(:user, email: "unwanted@example.com")
    create(:editorial_remark, edition:, author: wanted)
    create(:editorial_remark, edition:, author: unwanted)

    get :index, params: { email: "wanted@example.com" }

    assert_select ".govuk-table__cell", text: "wanted@example.com"
    assert_select ".govuk-table__cell", text: "unwanted@example.com", count: 0
  end

  view_test "GET :index shows no activity when the email matches no user" do
    login_as :gds_admin
    edition = create(:draft_edition)
    create(:editorial_remark, edition:, author: create(:user))

    get :index, params: { email: "nobody@example.com" }

    assert_select ".govuk-table__row", count: 0
    assert_select ".govuk-error-message", text: /No user found/
  end

  view_test "GET :index links to older activity, keeping the filter, when there is more to show" do
    login_as :gds_admin
    edition = create(:draft_edition)
    wanted = create(:user, email: "wanted@example.com")
    create_list(:editorial_remark, Admin::ActivityController::PER_PAGE + 1, edition:, author: wanted)

    get :index, params: { email: wanted.email }

    assert_select ".govuk-table__body .govuk-table__row", count: Admin::ActivityController::PER_PAGE
    assert_select ".govuk-pagination__next a[href*='email=wanted%40example.com'][href*='cursor%5Bremark%5D=']"
  end

  view_test "GET :index puts the filter in the sidebar, and the activity next to it" do
    login_as :gds_admin
    create(:editorial_remark, edition: create(:draft_edition), author: create(:user))

    get :index

    assert_select ".govuk-grid-column-one-third .app-view-filter form[method=get] input[name=email]"
    assert_select ".govuk-grid-column-one-third .app-view-filter input[name=from_date]"
    assert_select ".govuk-grid-column-one-third .app-view-filter input[name=to_date]"
    assert_select ".govuk-grid-column-two-thirds .govuk-table"
    assert_select ".app-view-filter a[href='#{admin_activity_path}']", text: "Reset all fields"
  end

  view_test "GET :index has a drop-down of the types of activity, between the email address and the dates, defaulting to All" do
    login_as :gds_admin

    get :index

    field_names = css_select(".app-view-filter input:not([type=submit]), .app-view-filter select").map { |field| field["name"] }

    assert_equal %w[email type from_date to_date], field_names
    assert_select ".app-view-filter select[name=type] option[value=''][selected]", text: "All"
  end

  view_test "GET :index groups the types of activity, including publishing activity, in one drop-down" do
    login_as :gds_admin

    get :index

    {
      "Editions" => ["Edition created", "Edition updated"],
      "Publishing activity" => ["Submitted for review", "Rejected", "Scheduled", "Published", "Withdrawn", "Unpublished", "Deleted"],
      "Other" => ["Editorial remark added", "Content republished"],
    }.each do |group, labels|
      assert_select ".app-view-filter select[name=type] optgroup[label='#{group}'] option", count: labels.size
      labels.each do |label|
        assert_select ".app-view-filter select[name=type] optgroup[label='#{group}'] option", text: label
      end
    end
    assert_select ".app-view-filter select[name=state]", count: 0
  end

  view_test "GET :index filters by publishing activity, and shows it in the form" do
    admin = login_as :gds_admin
    edition = create(:draft_edition)
    edition.versions.create!(event: "update", user: admin, state: "published")
    edition.versions.create!(event: "update", user: admin, state: "withdrawn")

    get :index, params: { type: "withdrawn" }

    assert_select ".govuk-table__body .govuk-table__row", count: 1
    assert_select ".govuk-table__cell", text: "Updated (withdrawn)"
    assert_select ".app-view-filter select[name=type] option[value=withdrawn][selected]"
  end

  view_test "GET :index keeps publishing activity in the link to older activity" do
    admin = login_as :gds_admin
    edition = create(:draft_edition)
    (Admin::ActivityController::PER_PAGE + 1).times { edition.versions.create!(event: "update", user: admin, state: "published") }

    get :index, params: { type: "published" }

    assert_select ".govuk-pagination__next a[href*='type=published']"
  end

  view_test "GET :index filters by the type of activity, and shows it in the form" do
    admin = login_as :gds_admin
    create(:editorial_remark, edition: create(:draft_edition), author: admin)
    create(:republishing_event, user: admin)

    get :index, params: { type: "remark" }

    assert_select ".govuk-table__body .govuk-table__row", count: 1
    assert_select ".govuk-table__cell", text: "Added editorial remark"
    assert_select ".app-view-filter select[name=type] option[value=remark][selected]"
  end

  view_test "GET :index shows all activity when the type of activity is unknown" do
    admin = login_as :gds_admin
    create(:editorial_remark, edition: create(:draft_edition), author: admin)
    create(:republishing_event, user: admin)

    get :index, params: { type: "nonsense" }

    assert_select ".govuk-table__cell", text: "Added editorial remark"
    assert_select ".govuk-table__cell", text: "Republished content"
    assert_select ".app-view-filter select[name=type] option[value=''][selected]"
  end

  view_test "GET :index keeps the type of activity in the link to older activity" do
    admin = login_as :gds_admin
    create_list(:editorial_remark, Admin::ActivityController::PER_PAGE + 1, edition: create(:draft_edition), author: admin)

    get :index, params: { type: "remark" }

    assert_select ".govuk-pagination__next a[href*='type=remark']"
  end

  view_test "GET :index filters by a range of dates, including all of both days, and shows it in the form" do
    login_as :gds_admin
    edition = create(:draft_edition)
    inside = create(:user, email: "inside@example.com")
    outside = create(:user, email: "outside@example.com")
    create(:editorial_remark, edition:, author: outside, created_at: Time.zone.parse("2026-12-09 23:59:59"))
    create(:editorial_remark, edition:, author: inside, created_at: Time.zone.parse("2026-12-10 00:00:00"))
    create(:editorial_remark, edition:, author: inside, created_at: Time.zone.parse("2026-12-11 23:59:59"))
    create(:editorial_remark, edition:, author: outside, created_at: Time.zone.parse("2026-12-12 00:00:00"))

    get :index, params: { from_date: "10/12/2026", to_date: "11/12/2026" }

    assert_select ".govuk-table__body .govuk-table__row", count: 2
    assert_select ".govuk-table__cell", text: "inside@example.com", count: 2
    assert_select "input[name=from_date][value='10/12/2026']"
    assert_select "input[name=to_date][value='11/12/2026']"
  end

  view_test "GET :index treats dates as UK dates, even when the clocks have gone forward" do
    login_as :gds_admin
    edition = create(:draft_edition)
    create(:editorial_remark, edition:, author: create(:user, email: "late@example.com"), created_at: Time.zone.parse("2026-06-30 23:30:00"))
    create(:editorial_remark, edition:, author: create(:user, email: "early@example.com"), created_at: Time.zone.parse("2026-07-01 00:30:00"))

    get :index, params: { from_date: "01/07/2026", to_date: "01/07/2026" }

    assert_select ".govuk-table__cell", text: "early@example.com"
    assert_select ".govuk-table__cell", text: "late@example.com", count: 0
  end

  view_test "GET :index shows an error, and no activity, when a date can't be understood" do
    login_as :gds_admin
    create(:editorial_remark, edition: create(:draft_edition), author: create(:user))

    get :index, params: { from_date: "not a date" }

    assert_select ".govuk-table__row", count: 0
    assert_select ".govuk-error-message", text: /The 'From date' is incorrect. It should be dd\/mm\/yyyy/
  end

  view_test "GET :index keeps the range of dates in the link to older activity" do
    login_as :gds_admin
    edition = create(:draft_edition)
    create_list(:editorial_remark, Admin::ActivityController::PER_PAGE + 1, edition:, author: create(:user), created_at: Time.zone.parse("2026-12-10 11:00"))

    get :index, params: { from_date: "10/12/2026", to_date: "11/12/2026" }

    assert_select ".govuk-pagination__next a[href*='from_date=10%2F12%2F2026'][href*='to_date=11%2F12%2F2026']"
  end

  view_test "GET :index ignores a malformed cursor" do
    login_as :gds_admin
    edition = create(:draft_edition)
    create(:editorial_remark, edition:, author: create(:user, email: "someone@example.com"))

    get :index, params: { cursor: "nonsense" }
    assert_response :success

    get :index, params: { cursor: { remark: "nonsense" } }
    assert_select ".govuk-table__body .govuk-table__row", text: /someone@example.com/
  end

  view_test "GET :index shows the older activity that the link leads to" do
    login_as :gds_admin
    edition = create(:draft_edition)
    wanted = create(:user, email: "wanted@example.com")
    create_list(:editorial_remark, Admin::ActivityController::PER_PAGE + 1, edition:, author: wanted)
    get :index, params: { email: wanted.email }
    cursor = css_select(".govuk-pagination__next a").first["href"][/cursor%5Bremark%5D=(\d+)/, 1]

    get :index, params: { email: wanted.email, cursor: { remark: cursor } }

    assert_select ".govuk-table__body .govuk-table__row", count: 1
    assert_select ".govuk-pagination__next", count: 0
  end
end
