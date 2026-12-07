
require 'net/http'
require 'json'
require 'uri'

class MercadoPagoClient
  class Error < StandardError; end

  def self.enabled?
    ENV['MERCADO_PAGO_ENABLED'] == 'true' &&
      ENV['MERCADO_PAGO_ACCESS_TOKEN'].present?
  end

  def self.request(method, path, body = nil)
    uri = URI('https://api.mercadopago.com' + path)

    req = {
      get: Net::HTTP::Get,
      post: Net::HTTP::Post,
      put: Net::HTTP::Put
    }.fetch(method).new(uri)

    req['Authorization'] =
      "Bearer #{ENV.fetch('MERCADO_PAGO_ACCESS_TOKEN')}"

    req['Content-Type'] = 'application/json'
    req.body = JSON.generate(body) if body

    response = Net::HTTP.start(
      uri.host,
      uri.port,
      use_ssl: true,
      open_timeout: 5,
      read_timeout: 15
    ) { |http| http.request(req) }

    unless response.is_a?(Net::HTTPSuccess)
      details = JSON.parse(response.body) rescue {}

      Rails.logger.error(
        "[Mercado Pago] HTTP #{response.code} " \
        "error=#{details['error']} " \
        "message=#{details['message']}"
      )

      raise Error, "Mercado Pago HTTP #{response.code}"
    end

    JSON.parse(response.body)

  rescue IOError, SystemCallError,
         Timeout::Error, JSON::ParserError => e
    raise Error, e.class.name
  end
end
