module AdminActivityHelper
  def add_editorial_remark(author, title, created_at: nil)
    edition = Edition.find_by(title:) || create(:draft_publication, title:)

    create(:editorial_remark, edition:, author:, created_at: created_at || Time.zone.now)
  end

  # An edition can appear in several rows (it has been created, remarked on, published...),
  # so find the one for this user, this activity and this item.
  def activity_row(email, description, item_text)
    cells = [email, description, item_text].map { |text| Regexp.escape(text) }.join(" ")

    find(".govuk-table__body .govuk-table__row", text: /#{cells}/)
  end

  def expect_activity(description, email, edition)
    row = activity_row(email, description, edition.title)

    expect(row).to have_link(edition.title, href: admin_edition_path(edition))
  end
end

World(AdminActivityHelper)

Given(/^another user called "([^"]*)" with email address "([^"]*)" exists$/) do |name, email|
  create(:writer, name:, email:)
end

Given(/^an access limited publication "([^"]*)" exists$/) do |title|
  @access_limited_edition = create(:draft_publication, :access_limited_by_organisations, title:)
end

Given(/^I have added an editorial remark to the publication "([^"]*)"$/) do |title|
  add_editorial_remark(@user, title)
end

Given(/^"([^"]*)" has added an editorial remark to the publication "([^"]*)"$/) do |author_name, title|
  add_editorial_remark(User.find_by!(name: author_name), title)
end

Given(/^"([^"]*)" has added (\d+) editorial remarks to the publication "([^"]*)"$/) do |author_name, count, title|
  author = User.find_by!(name: author_name)
  count.to_i.times { add_editorial_remark(author, title) }
end

Given(/^"([^"]*)" added an editorial remark to the publication "([^"]*)" on (\d{2}\/\d{2}\/\d{4})$/) do |author_name, title, date|
  add_editorial_remark(User.find_by!(name: author_name), title, created_at: Time.zone.strptime(date, "%d/%m/%Y").change(hour: 12))
end

Given(/^I have added an editorial remark to the access limited publication$/) do
  create(:editorial_remark, edition: @access_limited_edition, author: @user)
end

When(/^I go to the activity dashboard$/) do
  visit admin_root_path
  within(".govuk-service-navigation") { click_link "Activity" }
end

When(/^I try to visit the activity dashboard directly$/) do
  visit admin_activity_path
end

When(/^I filter the activity by the user "([^"]*)"$/) do |email|
  within ".app-view-filter" do
    fill_in "User's email address", with: email
    click_on "Search"
  end
end

When(/^I filter the activity by "([^"]*)"$/) do |activity|
  within ".app-view-filter" do
    within("#type_filter") { select activity }
    click_on "Search"
  end
end

When(/^I filter the activity from "([^"]*)" to "([^"]*)"$/) do |from, to|
  within ".app-view-filter" do
    fill_in "From", with: from, exact: true
    fill_in "To", with: to, exact: true
    click_on "Search"
  end
end

When(/^I choose "Older activity"$/) do
  click_link "Older activity"
end

Then(/^I should not see "([^"]*)" in the main navigation$/) do |link|
  expect(page).not_to have_css(".govuk-service-navigation__item", text: link)
end

Then("I can see the activity {string} by me on {edition}") do |description, edition|
  expect_activity(description, @user.email, edition)
end

Then("I can see the activity {string} by {string} on {edition}") do |description, email, edition|
  expect_activity(description, email, edition)
end

Then("I can see the activity {string} by me on the access limited publication, without its title") do |description|
  edition = @access_limited_edition
  redacted_title = "Access-limited edition ##{edition.id}"
  row = activity_row(@user.email, description, redacted_title)

  expect(row).to have_link(redacted_title, href: admin_edition_path(edition))
  expect(page).not_to have_content(edition.title)
end

Then("I should not see any activity on {edition}") do |edition|
  expect(page).not_to have_link(edition.title)
end

Then("I should not see the activity {string}") do |description|
  expect(page).not_to have_css(".govuk-table__cell", exact_text: description)
end

Then("I can see {int} activity/activities") do |count|
  expect(page).to have_css(".govuk-table__body .govuk-table__row", count:)
end

Then(/^I cannot choose to see older activity$/) do
  expect(page).not_to have_link("Older activity")
end
