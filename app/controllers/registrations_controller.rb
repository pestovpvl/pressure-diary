class RegistrationsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]

  def new
    @user = User.new(locale: preferred_guest_locale)
  end

  def create
    @user = User.new(registration_params.merge(locale: preferred_guest_locale))

    if @user.save
      start_new_session_for(@user)
      redirect_to root_path, notice: t("messages.registration_created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def registration_params
      params.expect(user: %i[email_address password password_confirmation timezone])
    end
end
