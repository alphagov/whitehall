require "test_helper"

class PublishesToPublishingApiToggleTest < ActiveSupport::TestCase
  test "does not push models that include PublishesToPublishingApi on commit by default" do
    create(:organisation)

    assert_not_requested :put, %r{/v2/content/}
  end

  class OptedInTest < ActiveSupport::TestCase
    enable_publishes_to_publishing_api

    test "pushes models that include PublishesToPublishingApi on commit when opted in" do
      create(:organisation)

      assert_requested :put, %r{/v2/content/}
    end
  end

  class OptedInThenDefaultTest < ActiveSupport::TestCase
    test "does not leak the opt-in into tests that follow an opted-in class" do
      assert_not PublishesToPublishingApiToggle.enabled
    end
  end
end
