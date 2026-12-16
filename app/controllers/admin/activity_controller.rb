class Admin::ActivityController < Admin::BaseController
  PER_PAGE = 50

  before_action :enforce_permissions!

  def index
    @email = params[:email].to_s.strip
    @user = User.find_by(email: @email) if @email.present?
    @user_not_found = @email.present? && @user.nil?
    @type = params[:type].presence_in(ActivityFeed::TYPES.keys)
    @from_date = params[:from_date].to_s.strip
    @to_date = params[:to_date].to_s.strip
    from = parse_date(@from_date)
    to = parse_date(@to_date)
    @invalid_dates = { from_date: @from_date.present? && from.nil?, to_date: @to_date.present? && to.nil? }

    return if @user_not_found || @invalid_dates.values.any?

    @page = ActivityFeed.new(user: @user, type: @type, from: from&.beginning_of_day, to: to&.end_of_day, per_page: PER_PAGE, cursor:).page
  end

private

  # Parses dates in the same way as the search for documents does, but as UK dates.
  def parse_date(value)
    Chronic.parse(value, endian_precedence: :little, guess: :begin)&.to_date&.in_time_zone if value.present?
  end

  def cursor
    return {} unless params[:cursor].respond_to?(:permit)

    params[:cursor].permit(:version, :remark, :republishing)
                   .to_h.symbolize_keys
                   .transform_values(&:to_i)
                   .select { |_source, id| id.positive? }
  end

  def enforce_permissions!
    enforce_permission!(:view, :activity)
  end
end
