class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  helper_method :current_user, :signed_in?, :restricted_fields

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def signed_in?
    current_user.present?
  end

  # T5-24: Built-in fields this viewer may not read by any route. Every place
  # that reads, searches, filters, or sorts alumni data goes through this.
  def restricted_fields
    @restricted_fields ||= signed_in? ? [] : HiddenField.keys_for("member")
  end

  # T5-13: Guards the executive-only actions. Viewing, searching, sorting,
  # and filtering stay open to any TASK member.
  def require_sign_in
    return if signed_in?

    redirect_to alumni_path, alert: "You must sign in to manage alumni records."
  end
end
