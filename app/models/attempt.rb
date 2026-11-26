class Attempt < ApplicationRecord
  STUDY_TIME_ZONE = "Brasilia"

  scope :on_study_day, ->(time = Time.current) do
    day_start = time.in_time_zone(STUDY_TIME_ZONE).beginning_of_day
    where(created_at: day_start...(day_start + 1.day))
  end

  belongs_to :user
  belongs_to :question

  validates :answer, presence: true

  scope :correct, -> { where(correct: true) }
  scope :incorrect, -> { where(correct: false) }
end