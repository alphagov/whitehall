class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :edition, class_name: "StandardEdition"
  has_many :navigation_items, -> { order("navigation_items.position ASC") }, dependent: :destroy # `position: nil` items should go at the bottom of the list
end
