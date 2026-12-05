class CreateCharacters < ActiveRecord::Migration[8.1]
  def change
    create_table :characters do |t|
      t.string :name, null: false
      t.string :color, null: false
      t.date :birthday

      t.timestamps
    end
  end
end
