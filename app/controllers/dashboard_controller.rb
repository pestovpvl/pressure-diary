class DashboardController < ApplicationController
  def show
    @active_series = Current.user.measurement_series.includes(:readings).find_by(finished_at: nil)
    @active_series = nil if @active_series&.destroy_if_empty_and_active!
    @today_readings = Current.user.readings.includes(:tags)
      .where(measured_at: Time.zone.today.all_day).recent_first
  end
end
