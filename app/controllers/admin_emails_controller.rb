# T5-28: Allows approved administrators to manage administrative access.
class AdminEmailsController < ApplicationController
  before_action :require_admin

  def index
    @admin_emails = AdminEmail.order(:email)
    @admin_email = AdminEmail.new
  end

  def create
    @admin_email = AdminEmail.new(admin_email_params)

    if @admin_email.save
      redirect_to admin_emails_path,
                  notice: "Administrator was successfully added."
    else
      @admin_emails = AdminEmail.order(:email)
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    admin_email = AdminEmail.find(params[:id])

    if admin_email.email == current_user.email.downcase
      redirect_to admin_emails_path,
                  alert: "You cannot remove your own administrative access."
    elsif AdminEmail.count <= 1
      redirect_to admin_emails_path,
                  alert: "You cannot remove the last administrator."
    else
      admin_email.destroy!
      redirect_to admin_emails_path,
                  notice: "Administrator was successfully removed.",
                  status: :see_other
    end
  end

  private

  def admin_email_params
    params.expect(admin_email: [ :email ])
  end
end
