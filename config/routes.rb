Rails.application.routes.draw do
  # Online help documentation
  get "help", to: "help#index", as: :help
  get "help/member", to: "help#member", as: :member_help
  get "help/executive", to: "help#executive", as: :executive_help
  get "help/executive-training", to: "help#executive_training", as: :executive_training_help
  get "help/member-training", to: "help#member_training", as: :member_training_help

  # Import routes precede the alumni member route (:id).
  get "alumni/import", to: "alumni_imports#new", as: :new_alumni_import
  post "alumni/import", to: "alumni_imports#upload", as: :alumni_import
  post "alumni/import/mapping", to: "alumni_imports#mapping", as: :mapping_alumni_import
  post "alumni/import/preview", to: "alumni_imports#preview", as: :preview_alumni_import
  post "alumni/import/confirm", to: "alumni_imports#confirm", as: :confirm_alumni_import
  post "alumni/import/cancel", to: "alumni_imports#cancel", as: :cancel_alumni_import

  post "alumni/confirm_bulk_destroy", to: "alumni#confirm_bulk_destroy", as: :confirm_bulk_destroy_alumni
  delete "alumni/bulk_destroy", to: "alumni#bulk_destroy", as: :bulk_destroy_alumni

  resources :alumni do
    # T5-25: Notes kept in the alumnus sidebar.
    resources :notes, only: %i[ create edit update destroy ]
    collection do
      get :export
    end
  end

  # T5-28: Administrators can grant or remove administrative access.
  resources :admin_emails, only: %i[ index create destroy ]

  # T5-26: Executives define extra fields on the alumni record here.
  resources :field_definitions, except: :show

  # T5-24: Saves the column choice made on Manage Fields.
  resource :directory_columns, only: :update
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
