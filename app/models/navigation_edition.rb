class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :edition, class_name: "StandardEdition"
  has_many :navigation_items, -> { order(Arel.sql("position IS NULL, position ASC, created_at")) }, dependent: :destroy # `position: nil` items should go at the bottom of the list
end
