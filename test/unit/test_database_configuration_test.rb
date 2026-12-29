require "test_helper"

class TestDatabaseConfigurationTest < ActiveSupport::TestCase
  test "does not use prepared statements, which cost an extra round trip per query when each query runs once" do
    assert_not ActiveRecord::Base.connection.prepared_statements
  end
end
