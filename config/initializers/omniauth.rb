# T5-13: Google sign-in. Credentials come from the environment so they are
# never committed; set GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET locally and
# as Heroku config vars.
Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2,
           ENV["GOOGLE_CLIENT_ID"],
           ENV["GOOGLE_CLIENT_SECRET"],
           hd: User::ALLOWED_EMAIL_DOMAIN,
           prompt: "select_account",
           scope: "email,profile"
end

OmniAuth.config.allowed_request_methods = %i[post]
