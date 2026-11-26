class Users::RegistrationsController < Devise::RegistrationsController
  rate_limit to: 10, within: 15.minutes, only: :create
end
