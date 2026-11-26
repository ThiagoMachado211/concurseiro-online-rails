module PerformanceHelper
  def performance_chart_points(trend, days, today)
    first_day = today - (days - 1)
    trend.map do |date, accuracy|
      x = days == 1 ? 352 : 48 + 608 * (date - first_day).to_f / (days - 1)
      y = 190 - 160 * accuracy / 100
      [date, accuracy, x.round(2), y.round(2)]
    end
  end
end
