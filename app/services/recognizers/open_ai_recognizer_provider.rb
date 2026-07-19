require "base64"
require "json"

module Recognizers
  class OpenAiRecognizerProvider
    class ConfigurationError < StandardError; end

    DEFAULT_MODEL = "gpt-5.6-luna"
    DEFAULT_TIMEOUT_SECONDS = 20
    DEFAULT_MAX_ATTEMPTS = 3
    MAX_TIMEOUT_SECONDS = 60
    MAX_ATTEMPTS = 3

    INSTRUCTIONS = <<~TEXT.freeze
      Analyze only the visible display of a digital blood pressure monitor.
      Extract SYS (systolic), DIA (diastolic), and pulse using the labels and
      positions shown on the display. Do not use numbers printed on the device
      body. Never guess a missing, obscured, blurred, or ambiguous digit. Return
      null for a value that cannot be read. Do not provide medical advice.
    TEXT

    OUTPUT_SCHEMA = {
      type: "object",
      additionalProperties: false,
      properties: {
        is_blood_pressure_monitor: { type: "boolean" },
        screen_readable: { type: "boolean" },
        systolic: { type: %w[integer null] },
        diastolic: { type: %w[integer null] },
        pulse: { type: %w[integer null] },
        confidence: {
          type: "object",
          additionalProperties: false,
          properties: {
            systolic: { type: "number" },
            diastolic: { type: "number" },
            pulse: { type: "number" }
          },
          required: %w[systolic diastolic pulse]
        }
      },
      required: %w[is_blood_pressure_monitor screen_readable systolic diastolic pulse confidence]
    }.freeze

    def initialize(client: nil, model: ENV.fetch("OPENAI_VISION_MODEL", DEFAULT_MODEL))
      @client = client
      @model = model
    end

    def call(image:)
      response = responses.create(**request_parameters(image))
      payload = parsed_payload(response)
      build_result(payload)
    rescue OpenAI::Errors::APITimeoutError
      error_result("provider_timeout")
    rescue OpenAI::Errors::RateLimitError
      error_result("provider_rate_limited")
    rescue ConfigurationError, OpenAI::Errors::AuthenticationError, OpenAI::Errors::PermissionDeniedError
      error_result("provider_auth_error")
    rescue OpenAI::Errors::APIConnectionError, OpenAI::Errors::InternalServerError
      error_result("provider_unavailable")
    rescue OpenAI::Errors::APIError
      error_result("provider_request_failed")
    rescue JSON::ParserError, KeyError, NoMethodError, TypeError, ArgumentError
      error_result("invalid_provider_response")
    end

    private
      attr_reader :model

      def responses
        return @client.responses if @client

        api_key = ENV["OPENAI_API_KEY"]
        raise ConfigurationError, "OPENAI_API_KEY is missing" if api_key.blank?

        @client = OpenAI::Client.new(
          api_key: api_key,
          timeout: timeout_seconds,
          max_retries: max_attempts - 1
        )
        @client.responses
      end

      def request_parameters(image)
        {
          model: model,
          store: false,
          reasoning: { effort: :none },
          max_output_tokens: 300,
          text: {
            format: {
              type: :json_schema,
              name: "blood_pressure_reading",
              strict: true,
              schema: OUTPUT_SCHEMA
            }
          },
          input: [
            {
              role: :user,
              content: [
                { type: :input_text, text: INSTRUCTIONS },
                { type: :input_image, detail: :original, image_url: jpeg_data_url(image) }
              ]
            }
          ]
        }
      end

      def jpeg_data_url(image)
        image.open do |file|
          "data:image/jpeg;base64,#{Base64.strict_encode64(file.read)}"
        end
      end

      def parsed_payload(response)
        content = response.output.flat_map(&:content).find { |item| item.respond_to?(:text) && item.text.present? }
        raise KeyError, "structured response is missing" unless content

        JSON.parse(content.text)
      end

      def build_result(payload)
        data = payload.stringify_keys
        return error_result("not_blood_pressure_monitor") unless data.fetch("is_blood_pressure_monitor")
        return error_result("screen_unreadable") unless data.fetch("screen_readable")

        systolic = data.fetch("systolic")
        diastolic = data.fetch("diastolic")
        pulse = data.fetch("pulse")
        confidence = normalized_confidence(data.fetch("confidence"))

        return error_result("screen_unreadable") if systolic.nil? || diastolic.nil?
        return error_result("invalid_provider_response") unless valid_values?(systolic, diastolic, pulse)

        BloodPressureRecognizer::Result.new(
          systolic: systolic,
          diastolic: diastolic,
          pulse: pulse,
          confidence: confidence,
          error_code: nil,
          provider: provider_id
        )
      end

      def normalized_confidence(value)
        confidence = value.respond_to?(:deep_to_h) ? value.deep_to_h : value.to_h
        confidence = confidence.stringify_keys.slice("systolic", "diastolic", "pulse")
        raise ArgumentError, "invalid confidence" unless confidence.size == 3
        raise ArgumentError, "invalid confidence" unless confidence.values.all? { |item| item.is_a?(Numeric) && item.between?(0, 1) }

        confidence
      end

      def valid_values?(systolic, diastolic, pulse)
        systolic.is_a?(Integer) && systolic.between?(40, 300) &&
          diastolic.is_a?(Integer) && diastolic.between?(30, 200) &&
          systolic > diastolic &&
          (pulse.nil? || (pulse.is_a?(Integer) && pulse.between?(25, 250)))
      end

      def error_result(code)
        BloodPressureRecognizer::Result.new(
          systolic: nil,
          diastolic: nil,
          pulse: nil,
          confidence: {},
          error_code: code,
          provider: provider_id
        )
      end

      def provider_id
        "openai:#{model}"
      end

      def timeout_seconds
        bounded_integer("OPENAI_TIMEOUT_SECONDS", DEFAULT_TIMEOUT_SECONDS, 1..MAX_TIMEOUT_SECONDS)
      end

      def max_attempts
        bounded_integer("RECOGNITION_MAX_ATTEMPTS", DEFAULT_MAX_ATTEMPTS, 1..MAX_ATTEMPTS)
      end

      def bounded_integer(name, default, range)
        value = Integer(ENV.fetch(name, default.to_s), 10)
        raise ArgumentError, "invalid provider configuration" unless range.cover?(value)

        value
      end
  end
end
