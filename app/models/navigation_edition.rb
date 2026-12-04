class NavigationEdition < ApplicationRecord
  belongs_to :navigation
  belongs_to :edition, class_name: "StandardEdition"
  has_many :navigation_items, dependent: :destroy
  delegate :content_id, to: :navigation

  def owner
    edition
  end
end
