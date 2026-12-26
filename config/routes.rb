# frozen_string_literal: true

require 'sidekiq/web'
require 'sidekiq-scheduler/web'

Rails.application.routes.draw do
  default_url_options host: ENV.fetch('APP_HOST')

  root 'pages#index'

  resources :pages, only: %i[index show], param: :page do
    collection do
      get :app
      post :submit_feedback
    end
  end
  resources :events, param: :code_name, only: %i[index show] do
    get :search, on: :collection
    get :map, on: :collection
    get :volunteering, on: :member
    get :live, on: :member
    get :route_map, on: :member
    resource :going_to, only: %i[create destroy]
    resource :favorite_event, only: :update
  end
  resources :activities, only: %i[index show] do
    get 'dashboard/:chart', action: :dashboard, on: :collection, as: :dashboard_chart
  end
  scope path: 'athletes' do
    get ':code/best_result', to: 'athletes#best_result', defaults: { format: :json }
    resources :duels, only: %i[index show] do
      get :protocol, on: :collection
    end
  end
  resources :athletes, only: %i[index show] do
    member do
      get :summary
      get :results
      get :volunteering
      get :friends
    end
    resources :statistics, module: :athletes, only: [] do
      collection do
        get :friends
        get :followers
        get :total_events
        get :total_trophies
        get :total_results
        get :personal_bests
        get :goals
        get :volunteering_chart
      end
    end
  end
  resources :volunteers, only: %i[new edit create update destroy]
  resources :volunteering_requests, only: %i[create destroy] do
    member do
      patch :accept
      patch :reject
    end
  end
  resources :badges, only: %i[index show] do
    collection do
      get :achievements
      get :funruns
      get :archive
    end
  end
  resources :clubs, param: :slug, only: %i[index show] do
    get :search, on: :collection
    get :last_week, on: :member, path: 'last-week'
  end
  resources :ratings, only: :index do
    collection do
      get :results
      get :table
      get :results_table
    end
  end
  resources :friendships, only: %i[create destroy]
  resources :auth_links, only: :show, module: :users, param: :token
  resources :email_sessions, only: :create, module: :users
  resources :articles, only: %i[index show], param: :page
  resources :team_members, path: 'team', only: :index

  resource :user, only: %i[show edit update destroy]
  scope path: :user, module: :users do
    resource :mobile_access, only: :destroy, controller: :mobile_access
    resources :mobile_sessions, only: :destroy
  end
  resource :cookie_consent, only: :create
  resolve('User') { [:user] }

  ActiveAdmin.routes(self)

  devise_for(
    :users,
    {
      path: :user,
      controllers: {
        sessions: 'users/sessions',
        registrations: 'users/registrations',
        confirmations: 'users/confirmations',
      },
      path_names: {
        sign_in: 'login',
        sign_out: 'logout',
      },
      sign_out_via: %i[delete get],
    },
  )

  get 'cup/authorize', to: 'cup#authorize'

  namespace :api, defaults: { format: :json } do
    namespace :internal do
      resource :user, only: [] do
        member do
          post :auth_link
          post :telegram_verification_code
        end
      end
      resource :athlete, only: :update
    end
    namespace :parkzhrun do
      resources :athletes, only: :update
      resources :activities, only: :create
    end
    namespace :cup do
      get 'athletes/search', to: 'athletes#search'
    end
    namespace :mobile do
      get 'athletes/search', to: '/athletes#index'
      post 'auth/otp', to: 'sessions#otp'
      post 'auth/session', to: 'sessions#create'
      delete 'auth/session', to: 'sessions#destroy'
      get 'me', to: 'profiles#show'
      scope module: :management do
        resources :activities, only: :show do
          get :upcoming, on: :collection
          member do
            patch :mode
            get :publication_readiness
            post :publish
          end
          resources :results, only: %i[create update destroy] do
            patch :reorder, on: :collection
            delete :drop_time, on: :member
            delete :drop_athlete, on: :member
          end
          resources :volunteers, only: %i[create update destroy]
        end
      end
      post 'activities/stopwatch', to: 'activities#stopwatch'
      post 'activities/live', to: 'activities#live'
      post 'activities/scanner', to: 'activities#scanner'
      post 'activities/validate', to: 'activities#validate'
    end
  end

  get 'up', to: 'rails/health#show'

  authenticate :user, ->(user) { user.super_admin? } do
    mount Sidekiq::Web => 'sidekiq'
    mount RailsPerformance::Engine => 'app_performance'
    mount PgHero::Engine => 'pg_stats'
    mount ActiveStorageDashboard::Engine => 'storage'
  end
end
