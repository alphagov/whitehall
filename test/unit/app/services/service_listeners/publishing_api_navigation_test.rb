require "test_helper"

module ServiceListeners
  class PublishingApiNavigationTest < ActiveSupport::TestCase
    setup do
      @navigation_edition = create(:navigation_edition)
    end

    test "presents a draft navigation edition when the edition draft is updated" do
      Whitehall::PublishingApi.expects(:save_draft).with(@navigation_edition)
      Services.publishing_api.expects(:publish).never

      PublishingApiNavigation.process(@navigation_edition, "update_draft")
    end
  end
end
