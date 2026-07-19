class MeasurementSeriesController < ApplicationController
  before_action :set_series, only: %i[show finish destroy]

  def create
    series = Current.user.measurement_series.new(started_at: Time.current)

    if series.save
      redirect_to new_reading_path(measurement_series_id: series.id), notice: t("messages.series_started")
    else
      redirect_to root_path, alert: series.errors.full_messages.to_sentence
    end
  end

  def show
    @readings = @series.readings.includes(:tags).order(:measured_at)
  end

  def finish
    if @series.finished_at?
      redirect_to @series, alert: t("messages.series_already_finished")
    elsif @series.readings.empty?
      redirect_to @series, alert: t("messages.series_empty")
    elsif @series.update(finished_at: Time.current)
      redirect_to @series, notice: t("messages.series_finished")
    else
      redirect_to @series, alert: @series.errors.full_messages.to_sentence
    end
  end

  def destroy
    @series.destroy!
    redirect_to readings_path, status: :see_other, notice: t("messages.series_deleted")
  end

  private
    def set_series
      @series = Current.user.measurement_series.find(params[:id])
    end
end
