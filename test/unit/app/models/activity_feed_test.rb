require "test_helper"

class ActivityFeedTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @edition = create(:draft_edition)
  end

  test "includes edition versions, editorial remarks and republishing events, most recent first" do
    version = @edition.versions.first
    version.update!(user: @user, created_at: 3.hours.ago)
    remark = create(:editorial_remark, edition: @edition, author: @user, created_at: 1.hour.ago)
    event = create(:republishing_event, user: @user, created_at: 2.hours.ago)

    entries = ActivityFeed.new(per_page: 10).page.entries

    assert_equal [remark, event, version], entries.map(&:record)
  end

  test "describes each kind of activity" do
    @edition.versions.first.update!(user: @user)
    create(:editorial_remark, edition: @edition, author: @user)
    create(:republishing_event, user: @user)

    descriptions = ActivityFeed.new(per_page: 10).page.entries.map(&:description)

    assert_includes descriptions, "Created (draft)"
    assert_includes descriptions, "Added editorial remark"
    assert_includes descriptions, "Republished content"
  end

  test "can be filtered to a single user" do
    other_user = create(:user)
    my_version = @edition.versions.first.tap { |version| version.update!(user: @user) }
    my_remark = create(:editorial_remark, edition: @edition, author: @user)
    my_event = create(:republishing_event, user: @user)
    create(:draft_edition).versions.first.update!(user: other_user)
    create(:editorial_remark, edition: @edition, author: other_user)
    create(:republishing_event, user: other_user)

    entries = ActivityFeed.new(user: @user, per_page: 10).page.entries

    assert_equal [my_event, my_remark, my_version].map(&:id).sort, entries.map { |entry| entry.record.id }.sort
    assert_equal [@user], entries.map(&:user).uniq
  end

  test "can be limited to one type of activity" do
    created = @edition.versions.first.tap { |version| version.update!(user: @user) }
    updated = @edition.versions.create!(event: "update", user: @user, state: "draft")
    remark = create(:editorial_remark, edition: @edition, author: @user)
    republished = create(:republishing_event, user: @user)

    { "created" => created, "updated" => updated, "remark" => remark, "republished" => republished }.each do |type, expected|
      entries = ActivityFeed.new(user: @user, type:, per_page: 10).page.entries

      assert_equal [expected], entries.map(&:record), "type #{type}"
    end
  end

  test "can be limited to publishing activity, which is the state an edition was put into" do
    publishing_types = ActivityFeed::TYPE_GROUPS.fetch("Publishing activity").keys
    versions = publishing_types.index_with do |state|
      @edition.versions.create!(event: "update", user: @user, state:)
    end
    @edition.versions.create!(event: "update", user: @user, state: "draft")
    build_stubbed(:editorial_remark, edition: @edition, author: @user)
    build_stubbed(:republishing_event, user: @user)

    versions.each do |type, version|
      entries = ActivityFeed.new(user: @user, type:, per_page: 20).page.entries

      assert_equal [version], entries.map(&:record), "type #{type}"
    end
  end

  test "only reads versions for publishing activity" do
    build_stubbed(:editorial_remark, edition: @edition, author: @user)

    tables = []
    callback = ->(*, payload) { tables.concat(payload[:sql].scan(/FROM `(\w+)`/).flatten) if payload[:sql].start_with?("SELECT") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActivityFeed.new(user: @user, type: "published", per_page: 10).page
    end

    assert_includes tables, "versions"
    assert_empty tables & %w[editorial_remarks republishing_events]
  end

  test "only reads the sources that the type of activity comes from" do
    create(:editorial_remark, edition: @edition, author: @user)

    tables = []
    callback = ->(*, payload) { tables.concat(payload[:sql].scan(/FROM `(\w+)`/).flatten) if payload[:sql].start_with?("SELECT") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActivityFeed.new(user: @user, type: "remark", per_page: 10).page
    end

    assert_includes tables, "editorial_remarks"
    assert_empty tables & %w[versions republishing_events]
  end

  test "can be limited to a time range, including its ends, for every kind of activity" do
    from = Time.zone.parse("2026-12-10 10:00")
    to = Time.zone.parse("2026-12-10 12:00")
    versions = [from - 1.second, from, to, to + 1.second].map do |time|
      create(:draft_edition).versions.first.tap { |version| version.update!(created_at: time) }
    end
    remarks = [from - 1.second, from, to, to + 1.second].map do |time|
      create(:editorial_remark, edition: @edition, author: @user, created_at: time)
    end
    events = [from - 1.second, from, to, to + 1.second].map do |time|
      create(:republishing_event, user: @user, created_at: time)
    end

    entries = ActivityFeed.new(from:, to:, per_page: 10).page.entries

    assert_equal [*versions, *remarks, *events].values_at(1, 2, 5, 6, 9, 10).map(&:id).sort,
                 entries.map { |entry| entry.record.id }.sort
  end

  test "can be limited to activity since a time, or until a time" do
    remarks = [1.day.ago, 1.hour.ago].map { |time| create(:editorial_remark, edition: @edition, author: @user, created_at: time) }

    assert_equal [remarks.last], ActivityFeed.new(user: @user, from: 2.hours.ago, per_page: 10).page.entries.map(&:record)
    assert_equal [remarks.first], ActivityFeed.new(user: @user, to: 2.hours.ago, per_page: 10).page.entries.map(&:record)
  end

  test "pages through all sources without gaps or repeats, following the cursor of each page" do
    # Created oldest first, as ids are what each source is paged by.
    oldest = create(:editorial_remark, edition: @edition, author: @user, created_at: 50.minutes.ago)
    event1 = create(:republishing_event, user: @user, created_at: 45.minutes.ago)
    remark2 = create(:editorial_remark, edition: @edition, author: @user, created_at: 40.minutes.ago)
    event2 = create(:republishing_event, user: @user, created_at: 35.minutes.ago)
    newest = create(:editorial_remark, edition: @edition, author: @user, created_at: 30.minutes.ago)

    first = ActivityFeed.new(user: @user, per_page: 2).page
    second = ActivityFeed.new(user: @user, per_page: 2, cursor: first.next_cursor).page
    third = ActivityFeed.new(user: @user, per_page: 2, cursor: second.next_cursor).page

    assert_equal [newest, event2], first.entries.map(&:record)
    assert_equal [remark2, event1], second.entries.map(&:record)
    assert_equal [oldest], third.entries.map(&:record)
    assert_nil third.next_cursor
  end

  test "keeps the position in a source that a page took nothing from" do
    create(:editorial_remark, edition: @edition, author: @user, created_at: 50.minutes.ago)
    create(:editorial_remark, edition: @edition, author: @user, created_at: 40.minutes.ago)
    create(:editorial_remark, edition: @edition, author: @user, created_at: 30.minutes.ago)
    create(:editorial_remark, edition: @edition, author: @user, created_at: 20.minutes.ago)
    event = create(:republishing_event, user: @user, created_at: 10.minutes.ago)

    first = ActivityFeed.new(user: @user, per_page: 2).page
    second = ActivityFeed.new(user: @user, per_page: 2, cursor: first.next_cursor).page
    third = ActivityFeed.new(user: @user, per_page: 2, cursor: second.next_cursor).page

    assert_equal [event], first.entries.map(&:record).grep(RepublishingEvent)
    assert_empty second.entries.map(&:record).grep(RepublishingEvent)
    assert_empty third.entries.map(&:record).grep(RepublishingEvent)
    assert_equal 5, (first.entries + second.entries + third.entries).size
  end

  test "has no next page when the last page is exactly full" do
    2.times { create(:editorial_remark, edition: @edition, author: @user) }

    page = ActivityFeed.new(user: @user, per_page: 2).page

    assert_equal 2, page.entries.size
    assert_nil page.next_cursor
  end

  test "reads each source only as far as the page needs, however deep the page is" do
    5.times { create(:editorial_remark, edition: @edition, author: @user) }
    cursor = ActivityFeed.new(user: @user, per_page: 2).page.next_cursor

    queries = []
    callback = ->(*, payload) { queries << payload if payload[:sql].start_with?("SELECT") && payload[:sql].include?("editorial_remarks") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActivityFeed.new(user: @user, per_page: 2, cursor:).page
    end

    assert_equal 1, queries.size
    assert_equal 3, queries.first[:type_casted_binds].last, "should only ask for a page, and one more to know if there's a next one"
    assert_no_match(/OFFSET/, queries.first[:sql])
  end
end
