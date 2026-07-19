class ReadingsController < ApplicationController
  before_action :set_reading, only: %i[edit update destroy]
  before_action :set_available_tags, only: %i[new create edit update]

  def index
    @readings_by_date = Current.user.readings.includes(:tags, :measurement_series)
      .recent_first.group_by { |reading| reading.measured_at.to_date }
    @series = Current.user.measurement_series.includes(:readings).recent_first
  end

  def new
    @reading = Current.user.readings.new(
      measured_at: Time.current.change(sec: 0),
      measurement_series: requested_series
    )
  end

  def create
    @reading = Current.user.readings.new(reading_params)
    prepare_confirmation_attributes

    if @reading.save
      redirect_to destination_for(@reading), notice: t("messages.reading_saved")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @reading.assign_attributes(reading_params.except(:measurement_series_id))
    prepare_confirmation_attributes

    if @reading.save
      redirect_to destination_for(@reading), notice: t("messages.reading_updated")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    series = @reading.measurement_series
    @reading.destroy!
    series_removed = remove_empty_active_series(series)

    if series_removed
      redirect_to root_path, status: :see_other, notice: t("messages.reading_deleted")
    else
      redirect_back fallback_location: readings_path, status: :see_other, notice: t("messages.reading_deleted")
    end
  end

  private
    def set_reading
      @reading = Current.user.readings.find(params[:id])
    end

    def set_available_tags
      @system_tags = Tag.system_tags
      @custom_tags = Current.user.tags.custom_tags
    end

    def requested_series
      return if params[:measurement_series_id].blank?

      Current.user.measurement_series.find(params[:measurement_series_id])
    end

    def reading_params
      params.expect(reading: [
        :systolic, :diastolic, :pulse, :measured_at, :comment,
        :excluded_from_series_average, :measurement_series_id, tag_ids: []
      ])
    end

    def prepare_confirmation_attributes
      @reading.timezone = Current.user.timezone
      @reading.input_source = :manual
      @reading.date_source = :manual
      @reading.confirmed_at ||= Time.current
      @reading.excluded_from_series_average = false unless @reading.measurement_series
    end

    def destination_for(reading)
      reading.measurement_series || root_path
    end

    def remove_empty_active_series(series)
      series&.destroy_if_empty_and_active! || false
    end
end
