class BloodPressureRecognizer
  Result = Data.define(:systolic, :diastolic, :pulse, :confidence, :error_code, :provider)

  def self.call(image:, provider: Recognizers::ProviderFactory.build)
    provider.call(image: image)
  end
end
