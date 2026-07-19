module StatisticsHelper
  CHART_WIDTH = 700.0
  CHART_HEIGHT = 180.0
  CHART_LEFT_PADDING = 58.0
  CHART_RIGHT_PADDING = 16.0
  CHART_VERTICAL_PADDING = 18.0

  def statistics_chart_segments(days, attribute)
    values = days.filter_map { |day| day.public_send(attribute) }
    return [] if values.empty?

    minimum, maximum = chart_bounds(values)
    segments = []
    current_segment = []

    days.each_with_index do |day, index|
      value = day.public_send(attribute)
      if value
        current_segment << chart_coordinate(index, value, days.size, minimum, maximum)
      elsif current_segment.any?
        segments << current_segment
        current_segment = []
      end
    end
    segments << current_segment if current_segment.any?
    segments
  end

  def statistics_chart_ticks(days, attribute)
    values = days.filter_map { |day| day.public_send(attribute) }
    return [] if values.empty?

    minimum, maximum = chart_bounds(values)
    midpoint = ((minimum + maximum) / 2.0).round

    [ maximum, midpoint, minimum ].uniq.map do |value|
      [ value, chart_y_coordinate(value, minimum, maximum) ]
    end
  end

  private
    def chart_bounds(values)
      minimum, maximum = values.minmax
      return [ minimum - 1, maximum + 1 ] if minimum == maximum

      padding = [ ((maximum - minimum) * 0.1).ceil, 1 ].max
      [ minimum - padding, maximum + padding ]
    end

    def chart_coordinate(index, value, days_count, minimum, maximum)
      x_range = CHART_WIDTH - CHART_LEFT_PADDING - CHART_RIGHT_PADDING
      x = CHART_LEFT_PADDING + (index.fdiv([ days_count - 1, 1 ].max) * x_range)
      y = chart_y_coordinate(value, minimum, maximum)
      format("%.2f,%.2f", x, y)
    end

    def chart_y_coordinate(value, minimum, maximum)
      y_range = CHART_HEIGHT - (2 * CHART_VERTICAL_PADDING)
      CHART_HEIGHT - CHART_VERTICAL_PADDING - ((value - minimum).fdiv(maximum - minimum) * y_range)
    end
end
