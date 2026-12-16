require "test_helper"

class VersionTest < ActiveSupport::TestCase
  test "is indexed by whodunnit, so the activity of a single user can be found without scanning the table" do
    assert ActiveRecord::Base.connection.index_exists?(:versions, :whodunnit)
  end

  test "is indexed by created_at, so the activity in a time range can be found without scanning the table" do
    assert ActiveRecord::Base.connection.index_exists?(:versions, :created_at)
  end
end
