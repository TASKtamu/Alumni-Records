class User < ApplicationRecord
  # T5-13: Only Texas A&M accounts may sign in. TASK's own account
  # (tasktamu@tamu.edu) is a tamu.edu address, so a domain check is enough
  # to keep sign-in inside the university without maintaining a user list.
  ALLOWED_EMAIL_DOMAIN = "tamu.edu".freeze

  validates :email, presence: true, uniqueness: true
  validates :provider, :uid, presence: true
  validate :email_must_be_tamu

  # Finds or creates the user behind a Google sign-in. Returns nil when the
  # account is outside the allowed domain so the controller can deny access.
  def self.from_omniauth(auth)
    email = auth.info&.email.to_s.downcase
    return nil unless email.end_with?("@#{ALLOWED_EMAIL_DOMAIN}")

    user = find_or_initialize_by(provider: auth.provider, uid: auth.uid)
    user.email = email
    user.name = auth.info&.name
    user.save ? user : nil
  end

  private

  def email_must_be_tamu
    return if email.blank?

    unless email.downcase.end_with?("@#{ALLOWED_EMAIL_DOMAIN}")
      errors.add(:email, "must be a #{ALLOWED_EMAIL_DOMAIN} address")
    end
  end
end
