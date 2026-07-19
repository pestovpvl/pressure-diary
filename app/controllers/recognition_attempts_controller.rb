class RecognitionAttemptsController < ApplicationController
  before_action :set_attempt, only: %i[show confirm destroy]
  before_action :set_available_tags, only: %i[show confirm]

  def new
    @measurement_series = requested_series
    @attempt = Current.user.recognition_attempts.new(measurement_series: @measurement_series) if recognition_available?
  end

  def create
    @measurement_series = requested_series

    unless recognition_available?
      render :new, status: :service_unavailable
      return
    end

    upload = params.dig(:recognition_attempt, :image)

    unless acceptable_upload?(upload)
      render_upload_error(upload)
      return
    end

    @attempt = Current.user.recognition_attempts.new(attempt_attributes(upload))
    @attempt.save!
    attach_with_technical_name(upload)
    NormalizeRecognitionImageJob.perform_later(@attempt)
    redirect_to @attempt, notice: t("messages.photo_processing")
  rescue ActiveRecord::RecordInvalid, ActiveStorage::Error
    @attempt&.purge_images
    @attempt&.destroy
    render_upload_error(upload, :upload_failed)
  end

  def show
    @reading = proposed_reading if @attempt.review_status?
  end

  def confirm
    if params[:cancel]
      destroy
      return
    end

    unless @attempt.review_status?
      redirect_to @attempt, alert: t("recognition.not_ready")
      return
    end

    @reading = Current.user.readings.new(reading_params)
    prepare_reading

    if @reading.save
      destination = @reading.measurement_series || root_path
      @attempt.purge_images
      @attempt.destroy!
      redirect_to destination, notice: t("messages.photo_reading_saved")
    else
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    @attempt.purge_images
    @attempt.destroy!
    redirect_to root_path, status: :see_other, notice: t("messages.recognition_cancelled")
  end

  private
    def set_attempt
      @attempt = Current.user.recognition_attempts.find(params[:id])
    end

    def set_available_tags
      @system_tags = Tag.system_tags
      @custom_tags = Current.user.tags.custom_tags
    end

    def requested_series
      return if params[:measurement_series_id].blank?

      Current.user.measurement_series.where(finished_at: nil).find(params[:measurement_series_id])
    end

    def attempt_attributes(upload)
      resolved_date = MeasurementDateResolver.call(
        filename: upload.original_filename,
        timezone: Current.user.timezone
      )

      {
        measurement_series: @measurement_series,
        status: :pending,
        suggested_measured_at: resolved_date.measured_at,
        suggested_timezone: resolved_date.timezone,
        suggested_date_source: resolved_date.date_source,
        expires_at: RecognitionAttempt::HARD_TTL.from_now
      }
    end

    def acceptable_upload?(upload)
      upload.respond_to?(:tempfile) && upload.size.positive? &&
        upload.size <= RecognitionImageNormalizer::MAX_BYTES
    end

    def render_upload_error(upload, code = nil)
      @attempt ||= Current.user.recognition_attempts.new(measurement_series: @measurement_series)
      error = code || (upload.respond_to?(:size) && upload.size > RecognitionImageNormalizer::MAX_BYTES ? :file_too_large : :image_required)
      @attempt.errors.add(:base, t("recognition.errors.#{error}"))
      render :new, status: :unprocessable_entity
    end

    def attach_with_technical_name(upload)
      upload.tempfile.rewind
      @attempt.original_image.attach(
        io: upload.tempfile,
        filename: "#{SecureRandom.hex(20)}.upload",
        content_type: "application/octet-stream",
        identify: false
      )
    end

    def proposed_reading
      Current.user.readings.new(
        measurement_series: @attempt.measurement_series,
        systolic: @attempt.systolic,
        diastolic: @attempt.diastolic,
        pulse: @attempt.pulse,
        measured_at: @attempt.suggested_measured_at
      )
    end

    def reading_params
      params.expect(reading: [
        :systolic, :diastolic, :pulse, :measured_at, :comment,
        :excluded_from_series_average, tag_ids: []
      ])
    end

    def prepare_reading
      @reading.measurement_series = @attempt.measurement_series
      @reading.timezone = @attempt.suggested_timezone
      @reading.input_source = :photo
      @reading.date_source = submitted_time_changed? ? :manual : @attempt.suggested_date_source
      @reading.confirmed_at = Time.current
      @reading.excluded_from_series_average = false unless @reading.measurement_series
    end

    def submitted_time_changed?
      return true if @reading.measured_at.blank?

      format = "%Y-%m-%d %H:%M"
      submitted = @reading.measured_at.in_time_zone(@attempt.suggested_timezone).strftime(format)
      suggested = @attempt.suggested_measured_at.in_time_zone(@attempt.suggested_timezone).strftime(format)
      submitted != suggested
    end

    def recognition_available?
      Recognizers::ProviderFactory.available?
    end
end
