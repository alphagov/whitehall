class AddUniqueIndexToEditionLinks < ActiveRecord::Migration[8.1]
  def change
    add_index :edition_links, %i[edition_id document_id link_type], unique: true
  end
end
