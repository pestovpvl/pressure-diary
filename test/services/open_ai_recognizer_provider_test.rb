require "test_helper"
require "base64"

class OpenAiRecognizerProviderTest < ActiveSupport::TestCase
  Content = Data.define(:text)
  Message = Data.define(:content)
  Response = Data.define(:output)

  class RecordingResponses
    attr_reader :parameters

    def initialize(payload)
      @response = Response.new(output: [ Message.new(content: [ Content.new(text: payload.to_json) ]) ])
    end

    def create(**parameters)
      @parameters = parameters
      @response
    end
  end

  class RecordingClient
    attr_reader :responses

    def initialize(payload)
      @responses = RecordingResponses.new(payload)
    end
  end

  test "sends only an inline JPEG with stateless strict structured output" do
    attempt, file = normalized_attempt
    client = RecordingClient.new(valid_payload)

    result = Recognizers::OpenAiRecognizerProvider.new(client: client).call(image: attempt.normalized_image)
    parameters = client.responses.parameters
    image_input = parameters.dig(:input, 0, :content, 1)

    assert_equal [ 120, 80, 65 ], [ result.systolic, result.diastolic, result.pulse ]
    assert_equal "openai:gpt-5.6-luna", result.provider
    assert_nil result.error_code
    assert_equal false, parameters[:store]
    assert_equal({ effort: :none }, parameters[:reasoning])
    assert_equal true, parameters.dig(:text, :format, :strict)
    assert_equal :original, image_input[:detail]
    assert image_input[:image_url].start_with?("data:image/jpeg;base64,")
    assert_jpeg_data_url(image_input[:image_url])
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "rejects a photo that is not a blood pressure monitor" do
    result = call_with_payload(valid_payload.merge(is_blood_pressure_monitor: false))

    assert_equal "not_blood_pressure_monitor", result.error_code
    assert_nil result.systolic
  end

  test "does not guess an unreadable required value" do
    result = call_with_payload(valid_payload.merge(screen_readable: false, systolic: nil))

    assert_equal "screen_unreadable", result.error_code
    assert_nil result.systolic
  end

  test "allows a missing pulse for manual review" do
    result = call_with_payload(valid_payload.merge(pulse: nil))

    assert_nil result.error_code
    assert_nil result.pulse
  end

  test "rejects out of range values even when JSON matches the schema" do
    result = call_with_payload(valid_payload.merge(systolic: 800))

    assert_equal "invalid_provider_response", result.error_code
  end

  test "rejects uncalibrated confidence outside zero to one" do
    payload = valid_payload
    payload[:confidence] = payload[:confidence].merge(systolic: 1.5)

    assert_equal "invalid_provider_response", call_with_payload(payload).error_code
  end

  test "test environment always selects fake provider by default" do
    assert_instance_of Recognizers::FakeRecognizerProvider, Recognizers::ProviderFactory.build
    assert_instance_of Recognizers::OpenAiRecognizerProvider, Recognizers::ProviderFactory.build(name: "openai")
    assert Recognizers::ProviderFactory.external_provider?(name: "openai")
    assert_not Recognizers::ProviderFactory.external_provider?(name: "fake")
  end

  test "disabled is the safe default outside test" do
    assert_equal "disabled", Recognizers::ProviderFactory.configured_name(environment: "production", name: nil)
    assert_instance_of Recognizers::DisabledRecognizerProvider,
      Recognizers::ProviderFactory.build(name: "disabled", environment: "production")
  end

  test "fake configuration is disabled outside test" do
    name = Recognizers::ProviderFactory.configured_name(environment: "development", name: "fake")

    assert_equal "disabled", name
    assert_instance_of Recognizers::DisabledRecognizerProvider,
      Recognizers::ProviderFactory.build(name: "fake", environment: "production")
    assert_not Recognizers::ProviderFactory.available?(name: "fake", environment: "production", api_key: "present")
  end

  test "missing OpenAI configuration is unavailable without falling back to fake" do
    assert_not Recognizers::ProviderFactory.available?(name: "openai", environment: "production", api_key: nil)
    assert_instance_of Recognizers::OpenAiRecognizerProvider,
      Recognizers::ProviderFactory.build(name: "openai", environment: "production")
  end

  test "missing API key fails safely without making a request" do
    attempt, file = normalized_attempt

    api_key = ENV.delete("OPENAI_API_KEY")
    result = Recognizers::OpenAiRecognizerProvider.new.call(image: attempt.normalized_image)

    assert_equal "provider_auth_error", result.error_code
    assert_equal "openai:gpt-5.6-luna", result.provider
  ensure
    ENV["OPENAI_API_KEY"] = api_key if api_key
    attempt&.purge_images
    file&.close!
  end

  private
    def call_with_payload(payload)
      attempt, file = normalized_attempt
      Recognizers::OpenAiRecognizerProvider.new(client: RecordingClient.new(payload)).call(image: attempt.normalized_image)
    ensure
      attempt&.purge_images
      file&.close!
    end

    def normalized_attempt
      attempt = create_attempt
      file = build_image_file(format: :png)
      attach_original(attempt, file)
      RecognitionImageNormalizer.call(attempt: attempt)
      [ attempt, file ]
    end

    def valid_payload
      {
        is_blood_pressure_monitor: true,
        screen_readable: true,
        systolic: 120,
        diastolic: 80,
        pulse: 65,
        confidence: { systolic: 0.98, diastolic: 0.97, pulse: 0.96 }
      }
    end

    def assert_jpeg_data_url(data_url)
      encoded = data_url.delete_prefix("data:image/jpeg;base64,")
      Tempfile.create([ "provider-request", ".jpg" ]) do |image_file|
        image_file.binmode
        image_file.write(Base64.strict_decode64(encoded))
        image_file.flush
        image = Vips::Image.new_from_file(image_file.path, access: :sequential, fail_on: :warning)
        assert image.get("vips-loader").to_s.start_with?("jpegload")
      end
    end
end
