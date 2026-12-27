Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: "users/sessions",
    passwords: "users/passwords",
    registrations: "users/registrations"
  }

  root "home#index"

  get "termos-de-uso", to: "commercial_pages#terms", as: :terms
  get "politica-de-privacidade", to: "commercial_pages#privacy", as: :privacy
  get "suporte", to: "commercial_pages#support", as: :support

  resources :past_exams, only: [:index], path: "provas"

  resources :questions, only: [:index] do
    post :answer, on: :member
  end

  get "history", to: "history#index", as: :history
  get "desempenho", to: "performance#show", as: :performance



  post "webhooks/mercado_pago", to: "webhooks/mercado_pago#create" if Rails.env.test?
  post "webhooks/stripe", to: "webhooks/stripe#create"

  resource :subscription, only: [:show, :create, :destroy] do
    post :refresh
    post :portal
  end

  namespace :admin do
    root "dashboard#index"

    resources :questions do
      post :publish_batch, on: :collection
    end
    resource :question_import, only: [:new, :create]
    resource :structured_question_import, only: [:new, :create]
    resources :exam_imports, only: [:index, :new, :create, :show]

    resources :exam_boards, except: [:show]
    resources :institutions, except: [:show]
    resources :positions, except: [:show]
    resources :subjects, except: [:show]
    resources :topics, except: [:show]
    resources :exams, except: [:show]
  end

end
