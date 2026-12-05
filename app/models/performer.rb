class Performer < ApplicationRecord
  has_many :songs
  has_many :performer_members
  has_many :chatacters, through: :performer_members

  enum :type, { solo: "solo", unit: "unit" }
end
