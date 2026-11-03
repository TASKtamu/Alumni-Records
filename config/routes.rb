Rails.application.routes.draw do
  # Online help documentation
  get "help", to: "help#index", as: :help
  get "help/member", to: "help#member", as: :member_help
  get "help/executive", to: "help#executive", as: :executive_help
  get "help/executive-training", to: "help#executive_training", as: :executive_training_help
  get "help/member-training", to: "help#member_training", as: :member_training_help

  resources :alumni

  # T5-28: Administrators can grant or remove administrative access.
  resources :admin_emails, only: %i[ index create destroy ]

  # T5-26: Executives define extra fields on the alumni record here.
  resources :field_definitions, except: :show

  resources :tags, except: :show do
    resources :taggings, only: %i[ create destroy ]
  end

  # T5-13: Google sign-in. The OmniAuth middleware intercepts
  # POST /auth/google_oauth2 before it reaches the router, so only the
  # callback, failure, and logout paths need routes here.
  get    "auth/google_oauth2/callback", to: "sessions#create"
  get    "auth/failure",                to: "sessions#failure"
  delete "logout",                      to: "sessions#destroy", as: :logout

  root "alumni#index"
end
