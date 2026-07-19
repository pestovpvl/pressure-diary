module Recognizers
  class ProviderFactory
    DEFAULT_PROVIDER = "disabled"
    TEST_PROVIDER = "fake"

    class << self
      def build(name: configured_name, environment: Rails.env)
        case name
        when "fake"
          test_environment?(environment) ? FakeRecognizerProvider.new : DisabledRecognizerProvider.new
        when "openai" then OpenAiRecognizerProvider.new
        else DisabledRecognizerProvider.new
        end
      end

      def configured_name(environment: Rails.env, name: ENV["RECOGNITION_PROVIDER"])
        return TEST_PROVIDER if test_environment?(environment)
        return "openai" if name == "openai"

        DEFAULT_PROVIDER
      end

      def external_provider?(name: configured_name)
        name == "openai"
      end

      def available?(name: configured_name, environment: Rails.env, api_key: ENV["OPENAI_API_KEY"])
        return true if name == TEST_PROVIDER && test_environment?(environment)

        name == "openai" && api_key.present?
      end

      private
        def test_environment?(environment)
          environment.to_s == "test"
        end
    end
  end
end
