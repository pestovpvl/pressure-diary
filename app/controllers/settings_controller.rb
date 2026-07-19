class SettingsController < ApplicationController
  def show
    @user = Current.user
  end

  def update
    @user = Current.user

    if @user.update(settings_params)
      notice = I18n.with_locale(@user.locale) { I18n.t("messages.settings_saved") }
      redirect_to settings_path, notice: notice
    else
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    user = Current.user

    unless user.authenticate(params[:current_password])
      redirect_to settings_path, alert: t("messages.incorrect_deletion_password")
      return
    end

    terminate_session
    user.destroy!
    redirect_to new_session_path, status: :see_other, notice: t("messages.account_deleted")
  end

  private
    def settings_params
      params.expect(user: %i[timezone locale])
    end
end
