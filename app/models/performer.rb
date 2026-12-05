class Performer < ApplicationRecord
  has_many :songs
  has_many :performer_members
  has_many :characters, through: :performer_members
end
