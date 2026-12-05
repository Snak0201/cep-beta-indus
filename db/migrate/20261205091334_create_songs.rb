class CreateSongs < ActiveRecord::Migration[8.1]
  def change
    create_table :songs do |t|
      t.references :category, null: false, foreign_key: true
      t.references :performer, null: false, foreign_key: true
      t.string :title, null: false

      t.timestamps
    end
  end
end
