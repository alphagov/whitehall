module ServiceListeners
  class PublishingApiNavigation
    def self.process(navigation_edition, event)
      case event
      when "update_draft"
        Whitehall::PublishingApi.save_draft(navigation_edition)
      when "publish", "force_publish"
        Whitehall::PublishingApi.publish(navigation_edition)
      end
    end
  end
end
