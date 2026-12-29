require "test_helper"

module ServiceListeners
  class PublishingApiNavigationTest < ActiveSupport::TestCase
    enable_publishes_to_publishing_api

    setup do
      @navigation_edition = create(:navigation_edition)
    end

    test "presents a draft navigation edition when the edition draft is updated" do
      Whitehall::PublishingApi.expects(:save_draft).with(@navigation_edition)
      Services.publishing_api.expects(:publish).never

      PublishingApiNavigation.process(@navigation_edition, "update_draft")
    end

    test "publishes the navigation edition when the edition is published" do
      Services.publishing_api.expects(:publish).with(@navigation_edition.content_id, nil, locale: "en")

      PublishingApiNavigation.process(@navigation_edition, "publish")
    end

    test "publishes the navigation edition when the edition is force published" do
      Services.publishing_api.expects(:publish).with(@navigation_edition.content_id, nil, locale: "en")

      PublishingApiNavigation.process(@navigation_edition, "force_publish")
    end
  end
end
