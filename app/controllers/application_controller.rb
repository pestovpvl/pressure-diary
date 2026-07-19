class ApplicationController < ActionController::Base
  include Authentication
  around_action :use_locale
  around_action :use_user_timezone

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private
    def use_locale(&block)
      user = Current.user || resume_session&.user
      locale = user&.locale.presence || preferred_guest_locale
      user.update_column(:locale, locale) if user && user.locale.blank?
      response.set_header("Content-Language", locale)
      I18n.with_locale(locale, &block)
    end

    def preferred_guest_locale
      requested_locale = params[:locale].presence_in(%w[en ru])

      if requested_locale
        cookies[:preferred_locale] = { value: requested_locale, expires: 1.year.from_now, same_site: :lax }
        requested_locale
      else
        cookies[:preferred_locale].presence_in(%w[en ru]) || detected_locale
      end
    end

    def detected_locale
      preferences = request.headers["Accept-Language"].to_s.downcase.split(",").each_with_index.filter_map do |entry, index|
        language, *parameters = entry.strip.split(";")
        locale = %w[en ru].find { |supported| language == supported || language.start_with?("#{supported}-") }
        next unless locale

        quality = parameters.filter_map { |parameter| parameter.delete_prefix("q=").to_f if parameter.start_with?("q=") }.first || 1.0
        [ locale, quality, index ]
      end

      preferences.max_by { |(_, quality, index)| [ quality, -index ] }&.first || "en"
    end

    def use_user_timezone(&block)
      Time.use_zone(Current.user&.timezone || "UTC", &block)
    end
end
