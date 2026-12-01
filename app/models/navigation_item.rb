class NavigationItem < ApplicationRecord
  belongs_to :navigation_edition
  belongs_to :child_document, class_name: "Document"

  validates :position, numericality: { greater_than_or_equal_to: 0, allow_nil: true }

  def child_edition
    child_document.latest_edition
  end
end
