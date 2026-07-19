require "tempfile"

module RecognitionImageTestHelper
  def build_image_file(format: :jpeg, width: 320, height: 240, alpha: false, metadata: false, orientation: nil)
    extension = format == :jpeg ? ".jpg" : ".#{format}"
    file = Tempfile.new([ "recognition-test-", extension ])
    image = Vips::Image.black(width, height).new_from_image([ 20, 80, 140 ])
    image = image.bandjoin(0) if alpha
    if metadata
      image = image.mutate do |mutable|
        mutable.set_type!(GObject::GSTR_TYPE, "exif-ifd0-ImageDescription", "private test metadata")
      end
    end
    if orientation
      image = image.mutate do |mutable|
        mutable.set_type!(GObject::GINT_TYPE, "orientation", orientation)
      end
    end

    case format
    when :jpeg then image.jpegsave(file.path, Q: 90)
    when :png then image.pngsave(file.path)
    when :webp then image.webpsave(file.path)
    when :heif then image.heifsave(file.path, Q: 90, compression: :av1)
    else raise ArgumentError, "unsupported test format"
    end

    file
  end

  def attach_original(attempt, file, filename: "private-original-name.jpg")
    file.rewind
    attempt.original_image.attach(
      io: file,
      filename: filename,
      content_type: "application/octet-stream",
      identify: false
    )
  end

  def create_attempt(user: users(:one), overrides: {})
    user.recognition_attempts.create!({
      status: :pending,
      suggested_measured_at: Time.current.change(sec: 0),
      suggested_timezone: user.timezone,
      suggested_date_source: :current_time,
      expires_at: RecognitionAttempt::HARD_TTL.from_now
    }.merge(overrides))
  end
end
