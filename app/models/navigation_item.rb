class NavigationItem < ApplicationRecord
  belongs_to :navigation_edition, touch: true
  belongs_to :child_document, class_name: "Document"

  validates :position, numericality: { greater_than_or_equal_to: 0 }

  before_validation :assign_ordering, on: :create

  def child_edition
    child_document.latest_edition
  end

  def assign_ordering
    return if position.present?

    current_max_position = navigation_edition.navigation_items.maximum(:position) || 0
    self.position = current_max_position + 1
  end
end
