class CreatePerformers < ActiveRecord::Migration[8.1]
  def change
    create_table :performers do |t|
      t.string :name
      t.boolean :solo, default: false, null: false

      t.timestamps
    end
  end
end
