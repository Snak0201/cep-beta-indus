class Character < ApplicationRecord
  has_many :performer_members
  has_many :performers, through: :performer_members

  validates :name, :color, presence: true
end
