module ApplicationHelper
  def timezone_options
    ActiveSupport::TimeZone.all
      .map { |zone| [ zone.to_s, zone.tzinfo.name ] }
      .uniq { |(_, identifier)| identifier }
  end

  def readings_count_label(count)
    t("readings.count", count: count)
  end

  def tag_display_name(tag)
    tag.system_kind? ? t("system_tags.#{tag.code}") : tag.name
  end

  def recognition_privacy_message
    key = Recognizers::ProviderFactory.external_provider? ? "recognition.privacy_openai" : "recognition.privacy"
    t(key)
  end
end
