class CreatePendingStorageDeletions < ActiveRecord::Migration[8.1]
  def change
    create_table :pending_storage_deletions do |t|
      t.string :key, null: false
      t.string :service_name, null: false
    end
  end
end
