# frozen_string_literal: true

class Users::SessionsController < Devise::SessionsController
  # before_action :configure_sign_in_params, only: [:create]

  # GET /resource/sign_in
  def new
    default_module = ConfigKey.find_by(name: "Default Module")
    if default_module.nil?
      ConfigKey.create(name: 'Default Module', setting_category_id: 1)
    end
    super
  end

  # POST /resource/sign_in
  def create
    super do |user|
      user.update_column(:must_change_password, true) if user.using_default_password?
      # Lets the sign-in page show this company's colour and logo next time on this device.
      cookies.signed.permanent[:last_tenant_id] = { value: user.tenant_id, httponly: true }
    end
  end

  # DELETE /resource/sign_out
  # def destroy
  #   super
  # end

  # protected

  # If you have extra params to permit, append them to the sanitizer.
  # def configure_sign_in_params
  #   devise_parameter_sanitizer.permit(:sign_in, keys: [:attribute])
  # end
end
