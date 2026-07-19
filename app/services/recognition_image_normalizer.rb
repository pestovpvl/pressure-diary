class RecognitionImageNormalizer
  MAX_BYTES = 10.megabytes
  MAX_PIXELS = 40_000_000
  MAX_LONG_EDGE = 2_048
  JPEG_QUALITY = 90
  ALLOWED_LOADERS = %w[jpegload pngload webpload].freeze

  class Error < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(code.to_s)
    end
  end

  def self.call(attempt:)
    new(attempt).call
  end

  def initialize(attempt)
    @attempt = attempt
  end

  def call
    raise Error, :missing_image unless attempt.original_image.attached?
    raise Error, :file_too_large if attempt.original_image.blob.byte_size > MAX_BYTES

    attempt.original_image.open do |source|
      image = load_and_validate(source.path)
      normalized = normalize(image)
      attach_jpeg(normalized)
    end

    attempt.original_image.purge
    attempt.normalized_image
  rescue Error
    attempt.purge_images
    raise
  rescue Vips::Error, ActiveStorage::IntegrityError
    attempt.purge_images
    raise Error, :invalid_image
  rescue StandardError
    attempt.purge_images
    raise Error, :normalization_failed
  end

  private
    attr_reader :attempt

    def load_and_validate(path)
      image = Vips::Image.new_from_file(path, access: :sequential, fail_on: :warning)
      loader = image.get("vips-loader").to_s.sub(/_(file|buffer)\z/, "")

      raise Error, :unsupported_format unless ALLOWED_LOADERS.include?(loader)
      raise Error, :pixel_limit_exceeded if image.width * image.height > MAX_PIXELS

      image
    end

    def normalize(image)
      image = image.autorot
      image = image.colourspace(:srgb)
      image = image.flatten(background: [ 255, 255, 255 ]) if image.has_alpha?

      scale = [ MAX_LONG_EDGE.fdiv([ image.width, image.height ].max), 1.0 ].min
      scale < 1.0 ? image.resize(scale) : image
    end

    def attach_jpeg(image)
      Tempfile.create([ "pressure-diary-normalized-", ".jpg" ]) do |file|
        image.jpegsave(file.path, Q: JPEG_QUALITY, strip: true, optimize_coding: true)
        verify_jpeg(file.path)
        file.rewind
        attempt.normalized_image.attach(
          io: file,
          filename: "#{SecureRandom.hex(20)}.jpg",
          content_type: "image/jpeg",
          identify: false
        )
      end
    end

    def verify_jpeg(path)
      image = Vips::Image.new_from_file(path, access: :sequential, fail_on: :warning)
      loader = image.get("vips-loader").to_s
      raise Error, :normalization_failed unless loader.start_with?("jpegload")
      raise Error, :normalization_failed if [ image.width, image.height ].max > MAX_LONG_EDGE
    end
end
