class EditionLink < ApplicationRecord
  belongs_to :edition
  belongs_to :document

  validates :document_id, uniqueness: { scope: %i[edition_id link_type] }

  scope :of_type, ->(type) { where(link_type: type) }
end
