# Loaded after devise.rb. Keep test delivery settings untouched.
if Rails.env.production? && ENV["SMTP_FROM"].to_s.match?(/\A[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+\z/)
  Devise.mailer_sender = ENV.fetch("SMTP_FROM")
end
