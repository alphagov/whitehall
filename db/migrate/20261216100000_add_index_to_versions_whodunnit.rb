class AddIndexToVersionsWhodunnit < ActiveRecord::Migration[8.1]
  def change
    add_index :versions, :whodunnit
  end
end
