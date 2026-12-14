class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :owner, class_name: "StandardEdition", foreign_key: :edition_id
  has_many :navigation_items, -> { extending(UserOrderableExtension).order("navigation_items.position ASC") }, dependent: :destroy
  delegate :content_id, to: :navigation

  def publishing_api_presenter
    PublishingApi::NavigationPresenter
  end
end
