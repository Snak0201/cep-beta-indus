class CreatePerformers < ActiveRecord::Migration[8.1]
  def change
    create_table :performers do |t|
      t.string :name
      t.string :type, null: false

      t.timestamps
    end
  end
end
