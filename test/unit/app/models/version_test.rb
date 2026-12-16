require "test_helper"

class VersionTest < ActiveSupport::TestCase
  test "is indexed by whodunnit, so the activity of a single user can be found without scanning the table" do
    assert ActiveRecord::Base.connection.index_exists?(:versions, :whodunnit)
  end
end
