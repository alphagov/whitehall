class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :edition, class_name: "StandardEdition"
  has_many :navigation_items, -> { extending(UserOrderableExtension).order("navigation_items.position ASC") }, dependent: :destroy
  delegate :content_id, to: :navigation
end
