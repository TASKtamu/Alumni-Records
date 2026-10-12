Rails.application.routes.draw do
  resources :alumni

  # T5-13: Google sign-in. The OmniAuth middleware intercepts
  # POST /auth/google_oauth2 before it reaches the router, so only the
  # callback, failure, and logout paths need routes here.
  get    "auth/google_oauth2/callback", to: "sessions#create"
  get    "auth/failure",                to: "sessions#failure"
  delete "logout",                      to: "sessions#destroy", as: :logout

  root "alumni#index"
end
