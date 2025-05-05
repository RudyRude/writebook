Rails.application.routes.draw do
  devise_for :users
  
  # Root path
  root "home#index"
  
  # Search
  resources :search, only: [:index] do
    collection do
      get :typeahead
    end
  end
  
  # Books
  resources :books do
    member do
      get :access_control
    end
    
    collection do
      post :grant_access
      delete :revoke_access
      patch :change_access
    end
    
    # Chapters
    resources :chapters do
      member do
        post :move_up
        post :move_down
        get :version
      end
      
      collection do
        post :autosave
        post :sync
        get :events
      end
    end
    
    # Assets
    resources :assets, only: [:index, :new, :create] do
      collection do
        get 'show/:filename', to: 'assets#show', as: :show
        delete 'destroy/:filename', to: 'assets#destroy', as: :destroy
      end
    end
    
    # Exports
    resources :exports, only: [:new, :create] do
      collection do
        get :templates
        get 'templates/new', to: 'exports#new_template', as: :new_template
        post 'templates', to: 'exports#create_template'
        delete 'templates/:template_id', to: 'exports#destroy_template', as: :destroy_template
      end
    end
  end
  
  # Exports (outside of books context)
  resources :exports, only: [:index, :show, :destroy] do
    member do
      get :download
    end
  end
  
  # Admin
  namespace :admin do
    root to: 'admin#index'
    get 'users', to: 'admin#users'
    get 'books', to: 'admin#books'
    get 'system_info', to: 'admin#system_info'
    get 'storage_stats', to: 'admin#storage_stats'
    post 'toggle_admin/:id', to: 'admin#toggle_admin', as: :toggle_admin
  end
  
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
  
  # PWA
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
end
