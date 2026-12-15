class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :owner, class_name: "StandardEdition", foreign_key: :edition_id
  has_many :navigation_items, -> { extending(UserOrderableExtension).order("navigation_items.position ASC") }, dependent: :destroy
  delegate :content_id, to: :navigation
  after_commit :present_draft_to_publishing_api, on: %i[create update], if: -> { owner.pre_publication? }

  def publishing_api_presenter
    PublishingApi::NavigationPresenter
  end

  def present_draft_to_publishing_api
    # Use NavigationEdition.find(id) to ensure we have the latest version of the record
    Whitehall::PublishingApi.save_draft(NavigationEdition.find(id))
  end
end
