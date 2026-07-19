class LanguagesController < ApplicationController
  allow_unauthenticated_access only: :update

  def update
    locale = params[:locale].presence_in(%w[en ru]) || "en"
    cookies[:preferred_locale] = { value: locale, expires: 1.year.from_now, same_site: :lax }
    redirect_to safe_return_path
  end

  private
    def safe_return_path
      path = params[:return_to].to_s
      path.start_with?("/") && !path.start_with?("//") ? path : new_session_path
    end
end
