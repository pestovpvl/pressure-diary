require "test_helper"

class MeasurementDateResolverTest < ActiveSupport::TestCase
  SUPPORTED_FILENAMES = {
    "IMG_20260718_081023.jpg" => [ 2026, 7, 18, 8, 10, 23 ],
    "IMG_20260718_0810.jpg" => [ 2026, 7, 18, 8, 10, 0 ],
    "2026-07-18_08-10-23.jpg" => [ 2026, 7, 18, 8, 10, 23 ],
    "2026-07-18 08.10.23.jpeg" => [ 2026, 7, 18, 8, 10, 23 ],
    "Screenshot_2026-07-18-08-10-23.png" => [ 2026, 7, 18, 8, 10, 23 ],
    "PXL_20260718_121023456.jpg" => [ 2026, 7, 18, 12, 10, 23 ],
    "20260718-081023.jpg" => [ 2026, 7, 18, 8, 10, 23 ],
    "photo_2026_07_18_08_10_23.heic" => [ 2026, 7, 18, 8, 10, 23 ],
    "WhatsApp Image 2026-07-18 at 08.10.23.jpeg" => [ 2026, 7, 18, 8, 10, 23 ]
  }.freeze

  test "resolves every supported filename format in the user's timezone" do
    travel_to Time.utc(2026, 7, 20, 12) do
      SUPPORTED_FILENAMES.each do |filename, components|
        result = resolve(filename, timezone: "America/New_York")
        expected = Time.find_zone!("America/New_York").local(*components)

        assert_equal expected, result.measured_at, filename
        assert_equal "America/New_York", result.timezone, filename
        assert_equal "filename", result.date_source, filename
      end
    end
  end

  test "allows prefixes suffixes uppercase extensions and safe basename extraction" do
    travel_to Time.utc(2026, 7, 20, 12) do
      result = resolve("C:\\private\\prefix_20260718-081023_extra.JPEG")
      assert_equal Time.utc(2026, 7, 18, 8, 10, 23), result.measured_at
      assert_equal "filename", result.date_source
    end
  end

  test "falls back for date without complete time" do
    travel_to Time.utc(2026, 7, 19, 14, 35, 42) do
      result = resolve("IMG_20260718.jpg", timezone: "America/New_York")
      assert_equal Time.find_zone!("America/New_York").local(2026, 7, 19, 10, 35), result.measured_at
      assert_equal "current_time", result.date_source
    end
  end

  test "falls back for ambiguous multiple timestamps" do
    travel_to Time.utc(2026, 7, 20, 12) do
      result = resolve("from_20260718-081023_to_20260719-091500.jpg")
      assert_equal Time.utc(2026, 7, 20, 12), result.measured_at
      assert_equal "current_time", result.date_source
    end
  end

  test "does not guess ambiguous day month year order" do
    travel_to Time.utc(2026, 7, 20, 12) do
      result = resolve("photo_07-08-2026_08-10-23.jpg")
      assert_equal "current_time", result.date_source
    end
  end

  test "rejects impossible values and unreasonable years" do
    filenames = %w[
      IMG_20260230_081023.jpg
      IMG_20260732_081023.jpg
      IMG_20260718_251023.jpg
      IMG_20260718_086023.jpg
      IMG_19990718_081023.jpg
      IMG_21010718_081023.jpg
    ]

    travel_to Time.utc(2026, 7, 20, 12) do
      filenames.each do |filename|
        assert_equal "current_time", resolve(filename).date_source, filename
      end
    end
  end

  test "rejects a filename timestamp implausibly far in the future" do
    travel_to Time.utc(2026, 7, 18, 8) do
      result = resolve("IMG_20260720_081023.jpg")
      assert_equal Time.utc(2026, 7, 18, 8), result.measured_at
      assert_equal "current_time", result.date_source
    end
  end

  test "rejects local time inside a daylight saving gap" do
    travel_to Time.utc(2026, 3, 10, 12) do
      result = resolve("2026-03-08_02-30-00.jpg", timezone: "America/New_York")
      assert_equal "current_time", result.date_source
    end
  end

  private
    def resolve(filename, timezone: "UTC")
      MeasurementDateResolver.call(filename:, timezone:)
    end
end
