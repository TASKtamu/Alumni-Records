class SessionsController < ApplicationController
  # T5-13: Google hands control back here after a sign-in attempt.
  def create
    user = User.from_omniauth(request.env["omniauth.auth"])

    if user
      session[:user_id] = user.id
      redirect_to alumni_path, notice: "Signed in as #{user.email}."
    else
      redirect_to alumni_path, alert: "Sign-in failed. Use a #{User::ALLOWED_EMAIL_DOMAIN} account."
    end
  end

  # Google redirects here when the user cancels or the provider errors.
  def failure
    redirect_to alumni_path, alert: "Sign-in was cancelled or could not be completed."
  end

  def destroy
    reset_session
    redirect_to alumni_path, notice: "Signed out.", status: :see_other
  end
end
