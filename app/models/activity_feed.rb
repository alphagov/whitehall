# A reverse-chronological feed of user activity, merged from the tables that
# record who did something and when.
#
# These tables are large, so a page is found by asking each source for the rows
# older than where the previous page stopped (the cursor), rather than by
# counting past the rows of all the previous pages. That makes every page as
# cheap as the first, but means there are no page numbers or last page.
#
# Each source is read newest-first by primary key, so there's no sort on an
# unindexed column. This relies on a row's id increasing with its created_at.
class ActivityFeed
  Entry = Data.define(:source, :created_at, :user, :description, :record)
  Page = Data.define(:entries, :next_cursor)

  # The types of activity that can be asked for, in groups, and what they're called.
  #
  # The publishing activity ones are the states an edition can be put into
  # that are about its publishing: a version records the state the edition was
  # put into, so these are the transitions into them. Editing a draft leaves it
  # a draft, and publishing a new edition doesn't record anything against the
  # edition that it supersedes, so neither of those is here.
  TYPE_GROUPS = {
    "Editions" => {
      "created" => "Edition created",
      "updated" => "Edition updated",
    },
    "Publishing activity" => {
      "submitted" => "Submitted for review",
      "rejected" => "Rejected",
      "scheduled" => "Scheduled",
      "published" => "Published",
      "withdrawn" => "Withdrawn",
      "unpublished" => "Unpublished",
      "deleted" => "Deleted",
    },
    "Other" => {
      "remark" => "Editorial remark added",
      "republished" => "Content republished",
    },
  }.freeze

  TYPES = TYPE_GROUPS.values.reduce(:merge).freeze

  PUBLISHING_STATES = TYPE_GROUPS.fetch("Publishing activity")

  SOURCE_OF_TYPE = {
    "remark" => :remark,
    "republished" => :republishing,
  }.freeze

  VERSION_EVENT_OF_TYPE = { "created" => "create", "updated" => "update" }.freeze

  def initialize(per_page:, user: nil, type: nil, from: nil, to: nil, cursor: {})
    @user = user
    @type = type
    @from = from
    @to = to
    @per_page = per_page
    @cursor = cursor
  end

  def page
    # Each source is asked for one more than a page, to know whether there's a
    # next page. Any of them could be where the most recent entries are, so
    # that's (per_page + 1) * the number of sources rows loaded, however few
    # are shown. For example, with 50 to a page and all three sources, up to
    # 153 rows (and the users and editions they refer to) are loaded, 50 are
    # shown, and the other 103 are discarded, and read again if the next page
    # is asked for. That's a fixed cost, unlike offsets, which cost more the
    # deeper the page.
    queues = sources.transform_values { |source| source.call(@per_page + 1) }

    entries = Array.new(@per_page) { take_most_recent(queues) }.compact
    more_to_show = queues.values.any?(&:any?)

    Page.new(entries:, next_cursor: (next_cursor(entries) if more_to_show))
  end

private

  def sources
    all = {
      version: method(:versions),
      remark: method(:remarks),
      republishing: method(:republishing_events),
    }

    return all unless @type

    all.slice(SOURCE_OF_TYPE.fetch(@type, :version))
  end

  # Takes from the front of whichever source has the most recent entry, so
  # that what has been taken from each source is always its newest entries.
  def take_most_recent(queues)
    queue = queues.values.reject(&:empty?).max_by { |entries| entries.first.created_at || Time.zone.at(0) }
    queue&.shift
  end

  def next_cursor(entries)
    @cursor.merge(
      entries.group_by(&:source).transform_values { |taken| taken.last.record.id },
    )
  end

  def within_time_range(scope)
    scope = scope.where(created_at: @from..) if @from
    scope = scope.where(created_at: ..@to) if @to
    scope
  end

  def older_than_cursor(scope, source)
    @cursor[source] ? scope.where(scope.arel_table[:id].lt(@cursor[source])) : scope
  end

  def versions(limit)
    scope = Version.all
    scope = scope.where(whodunnit: @user.id.to_s) if @user
    scope = scope.where(event: VERSION_EVENT_OF_TYPE[@type]) if VERSION_EVENT_OF_TYPE.key?(@type)
    scope = scope.where(state: @type) if PUBLISHING_STATES.key?(@type)
    older_than_cursor(within_time_range(scope), :version).includes(:user, :item).order(id: :desc).limit(limit).map do |version|
      verb = version.event == "create" ? "Created" : "Updated"
      description = version.state.present? ? "#{verb} (#{version.state})" : verb
      Entry.new(source: :version, created_at: version.created_at, user: version.user, description:, record: version)
    end
  end

  def remarks(limit)
    scope = EditorialRemark.all
    scope = scope.where(author_id: @user.id) if @user
    older_than_cursor(within_time_range(scope), :remark).includes(:author, :edition).order(id: :desc).limit(limit).map do |remark|
      Entry.new(source: :remark, created_at: remark.created_at, user: remark.author, description: "Added editorial remark", record: remark)
    end
  end

  def republishing_events(limit)
    scope = RepublishingEvent.all
    scope = scope.where(user_id: @user.id) if @user
    older_than_cursor(within_time_range(scope), :republishing).includes(:user).order(id: :desc).limit(limit).map do |event|
      Entry.new(source: :republishing, created_at: event.created_at, user: event.user, description: "Republished content", record: event)
    end
  end
end
