class StatisticsController < ApplicationController
  PERIODS = [ 7, 30 ].freeze

  def show
    @period = params[:period].to_i
    @period = PERIODS.first unless PERIODS.include?(@period)
    @end_date = Time.zone.today
    @start_date = @end_date - (@period - 1).days
    readings = Current.user.readings.where.not(confirmed_at: nil)
      .where(measured_at: @start_date.beginning_of_day..@end_date.end_of_day).order(:measured_at)
      .to_a
    @statistics = DailyReadingStatistics.call(
      readings:, start_date: @start_date, end_date: @end_date, timezone: Current.user.timezone
    )
  end
end
