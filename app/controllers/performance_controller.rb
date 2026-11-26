class PerformanceController < ApplicationController
  before_action :authenticate_user!
  before_action :require_paid_access!

  def show
    @periods = { 1 => "Hoje", 7 => "7 dias", 30 => "30 dias", 90 => "90 dias" }
    @days = @periods.keys.find { |days| days.to_s == params[:days] } || 30
    @today = Time.current.in_time_zone(Attempt::STUDY_TIME_ZONE).to_date
    report = PerformanceReport.new(current_user, today: @today)
    @activity = @periods.keys.index_with { |days| report.activity(days) }
    @subjects = report.subjects(@days)
    @weakest_subject = @subjects.last
    @trend = report.trend(@days, @weakest_subject[:id]) if @weakest_subject
    @topics = report.topics(@days)
  end

  private

  def require_paid_access!
    return if current_user.paid_access?

    redirect_to history_path, alert: "O painel Desempenho está disponível no plano pago."
  end
end
