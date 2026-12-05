class PerformerMember < ApplicationRecord
  belongs_to :performer
  belongs_to :character
end
