# Models that include PublishesToPublishingApi push to Publishing API on every
# commit. Nearly all tests create such models only as fixtures and don't care
# about the push, which costs ~8ms per record (patch_links, save_draft and
# publish each building a payload). So it's off by default in tests; classes
# that test the push opt in with `enable_publishes_to_publishing_api`.
module PublishesToPublishingApiToggle
  mattr_accessor :enabled, default: false

  def publish_to_publishing_api
    super if PublishesToPublishingApiToggle.enabled
  end

  def publish_gone_to_publishing_api
    super if PublishesToPublishingApiToggle.enabled
  end
end

PublishesToPublishingApi.prepend(PublishesToPublishingApiToggle)

class ActiveSupport::TestCase
  def self.enable_publishes_to_publishing_api
    setup { PublishesToPublishingApiToggle.enabled = true }
    teardown { PublishesToPublishingApiToggle.enabled = false }
  end
end
