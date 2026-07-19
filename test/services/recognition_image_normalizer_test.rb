require "test_helper"

class RecognitionImageNormalizerTest < ActiveSupport::TestCase
  test "normalizes JPEG PNG and WebP to stripped JPEG" do
    %i[jpeg png webp].each do |format|
      attempt = create_attempt
      file = build_image_file(format: format, width: 800, height: 600, metadata: format == :jpeg)
      attach_original(attempt, file)

      RecognitionImageNormalizer.call(attempt: attempt)

      assert_not attempt.original_image.attached?, "original #{format} should be purged"
      assert attempt.normalized_image.attached?, "normalized #{format} should be attached"
      assert_match(/\A[0-9a-f]{40}\.jpg\z/, attempt.normalized_image.filename.to_s)
      attempt.normalized_image.open do |normalized|
        image = Vips::Image.new_from_file(normalized.path)
        assert image.get("vips-loader").to_s.start_with?("jpegload")
        assert_equal [ 800, 600 ], [ image.width, image.height ]
        assert_not_includes image.get_fields, "exif-ifd0-ImageDescription"
      end
      attempt.purge_images
      file.close!
    end
  end

  test "resizes long edge to 2048 without changing proportions" do
    attempt = create_attempt
    file = build_image_file(width: 4_000, height: 2_000)
    attach_original(attempt, file)

    RecognitionImageNormalizer.call(attempt: attempt)

    attempt.normalized_image.open do |normalized|
      image = Vips::Image.new_from_file(normalized.path)
      assert_equal [ 2_048, 1_024 ], [ image.width, image.height ]
    end
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "does not enlarge a small image" do
    attempt = create_attempt
    file = build_image_file(width: 100, height: 50)
    attach_original(attempt, file)

    RecognitionImageNormalizer.call(attempt: attempt)

    attempt.normalized_image.open do |normalized|
      image = Vips::Image.new_from_file(normalized.path)
      assert_equal [ 100, 50 ], [ image.width, image.height ]
    end
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "flattens transparency onto white and removes alpha" do
    attempt = create_attempt
    file = build_image_file(format: :png, width: 20, height: 20, alpha: true)
    attach_original(attempt, file)

    RecognitionImageNormalizer.call(attempt: attempt)

    attempt.normalized_image.open do |normalized|
      image = Vips::Image.new_from_file(normalized.path)
      assert_equal 3, image.bands
      assert image.avg > 245
    end
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "applies orientation and strips the orientation metadata" do
    attempt = create_attempt
    file = build_image_file(width: 40, height: 20, orientation: 6)
    attach_original(attempt, file)

    RecognitionImageNormalizer.call(attempt: attempt)

    attempt.normalized_image.open do |normalized|
      image = Vips::Image.new_from_file(normalized.path)
      assert_equal [ 20, 40 ], [ image.width, image.height ]
      assert_equal :srgb, image.interpretation
      assert_not_includes image.get_fields, "orientation"
    end
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "rejects a decompression bomb by pixel count and purges original" do
    attempt = create_attempt
    file = build_image_file(format: :png, width: 7_000, height: 6_000)
    attach_original(attempt, file)

    error = assert_raises(RecognitionImageNormalizer::Error) do
      RecognitionImageNormalizer.call(attempt: attempt)
    end

    assert_equal :pixel_limit_exceeded, error.code
    assert_not attempt.original_image.attached?
    assert_not attempt.normalized_image.attached?
  ensure
    file&.close!
  end

  test "rejects invalid content even when filename claims JPEG and purges it" do
    attempt = create_attempt
    file = Tempfile.new([ "not-image", ".jpg" ])
    file.write("this is not an image")
    file.rewind
    attach_original(attempt, file)

    error = assert_raises(RecognitionImageNormalizer::Error) do
      RecognitionImageNormalizer.call(attempt: attempt)
    end

    assert_equal :invalid_image, error.code
    assert_not attempt.original_image.attached?
    assert_not attempt.normalized_image.attached?
  ensure
    file&.close!
  end
end
