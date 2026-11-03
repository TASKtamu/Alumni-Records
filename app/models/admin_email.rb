class AdminEmail < ApplicationRecord
  validates :email, presence: true, uniqueness: true
  validate :email_must_be_tamu

  before_validation :normalize_email

  private

  def normalize_email
    self.email = email.to_s.strip.downcase
  end

  def email_must_be_tamu
    return if email.blank?

    unless email.end_with?("@#{User::ALLOWED_EMAIL_DOMAIN}")
      errors.add(:email, "must be a #{User::ALLOWED_EMAIL_DOMAIN} address")
    end
  end
end
