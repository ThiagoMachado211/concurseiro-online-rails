class Users::SessionsController < Devise::SessionsController
  rate_limit to: 15, within: 5.minutes, only: :create
end
