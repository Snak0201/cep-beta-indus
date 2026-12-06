class CreatePerformerMembers < ActiveRecord::Migration[8.1]
  def change
    create_table :performer_members do |t|
      t.references :performer, null: false, foreign_key: true
      t.references :character, null: false, foreign_key: true

      t.timestamps
    end
  end
end
