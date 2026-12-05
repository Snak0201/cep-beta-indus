class Category < ApplicationRecord
  has_many :songs

  validates :name, presence: true
end
