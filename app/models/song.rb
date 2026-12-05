class Song < ApplicationRecord
  belongs_to :category
  belongs_to :performer

  validates :title, presence: true
end
