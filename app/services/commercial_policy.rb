# Configuration only: no database access, network calls or credentials in views.
require 'date'

class CommercialPolicy
  REQUIRED_PUBLIC = %w[
    COMMERCIAL_OPERATOR_TYPE COMMERCIAL_OPERATOR_NAME COMMERCIAL_OPERATOR_DOCUMENT
    COMMERCIAL_OPERATOR_ADDRESS COMMERCIAL_SUPPORT_EMAIL COMMERCIAL_LEGAL_UPDATED_ON
    COMMERCIAL_RETENTION_NOTICE COMMERCIAL_TRANSFER_NOTICE
  ].freeze
  SMTP_KEYS = %w[SMTP_HOST SMTP_USERNAME SMTP_PASSWORD SMTP_FROM].freeze

  def self.email?(value)
    value.to_s.match?(/\A[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+\z/)
  end

  def self.public_configuration_valid?
    return false unless REQUIRED_PUBLIC.all? { |key| ENV[key].present? }
    return false unless %w[pf pj].include?(ENV['COMMERCIAL_OPERATOR_TYPE'])
    document = ENV['COMMERCIAL_OPERATOR_DOCUMENT'].delete('./ -')
    valid_document = if ENV['COMMERCIAL_OPERATOR_TYPE'] == 'pf'
      document.match?(/\A\d{11}\z/)
    else
      document.match?(/\A[A-Za-z0-9]{14}\z/)
    end
    return false unless valid_document
    return false unless email?(ENV['COMMERCIAL_SUPPORT_EMAIL'])
    return false if ENV['COMMERCIAL_PRIVACY_EMAIL'].present? && !email?(ENV['COMMERCIAL_PRIVACY_EMAIL'])
    date = Date.iso8601(ENV['COMMERCIAL_LEGAL_UPDATED_ON'])
    date <= Date.current
  rescue ArgumentError, TypeError
    false
  end

  # These values are intended to be PUBLIC. Do not publish a partially
  # configured identity or any unapproved document/address.
  def self.approved?
    ENV['COMMERCIAL_LEGAL_READY'] == 'true' && public_configuration_valid?
  end

  def self.public_details
    return {} unless approved?
    {
      name: ENV.fetch('COMMERCIAL_OPERATOR_NAME'),
      type: ENV.fetch('COMMERCIAL_OPERATOR_TYPE'),
      document: ENV.fetch('COMMERCIAL_OPERATOR_DOCUMENT'),
      address: ENV.fetch('COMMERCIAL_OPERATOR_ADDRESS'),
      support_email: ENV.fetch('COMMERCIAL_SUPPORT_EMAIL'),
      privacy_email: ENV['COMMERCIAL_PRIVACY_EMAIL'].presence || ENV.fetch('COMMERCIAL_SUPPORT_EMAIL'),
      updated_on: ENV.fetch('COMMERCIAL_LEGAL_UPDATED_ON'),
      retention_notice: ENV.fetch('COMMERCIAL_RETENTION_NOTICE'),
      transfer_notice: ENV.fetch('COMMERCIAL_TRANSFER_NOTICE')
    }
  end

  def self.smtp_ready?
    SMTP_KEYS.all? { |key| ENV[key].present? } &&
      email?(ENV['SMTP_FROM']) &&
      ENV.fetch('SMTP_PORT', '587') == '587'
  end

  def self.registration_open?
    !Rails.env.production? || (approved? && smtp_ready? && ENV['COMMERCIAL_MAIL_VALIDATED'] == 'true')
  end

  def self.recovery_available?
    !Rails.env.production? || smtp_ready?
  end
end
