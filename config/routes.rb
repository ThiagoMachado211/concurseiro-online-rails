Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: "users/sessions",
    passwords: "users/passwords",
    registrations: "users/registrations"
  }

  root "home#index"

  resources :questions, only: [:index] do
    post :answer, on: :member
  end

  get "history", to: "history#index", as: :history
  get "desempenho", to: "performance#show", as: :performance



  post "webhooks/mercado_pago", to: "webhooks/mercado_pago#create"

  resource :subscription, only: [:show, :create, :destroy] do
    post :refresh
  end

  namespace :admin do
    root "dashboard#index"

    resources :questions
    resource :question_import, only: [:new, :create]

    resources :exam_boards, except: [:show]
    resources :institutions, except: [:show]
    resources :positions, except: [:show]
    resources :subjects, except: [:show]
    resources :topics, except: [:show]
    resources :exams, except: [:show]
  end

end
