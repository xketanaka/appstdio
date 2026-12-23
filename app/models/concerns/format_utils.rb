module FormatUtils
  def time_to_s(d)
    d.try(:strftime, "%Y/%m/%d %H:%M")
  end

  def date_to_s(d)
    d.try(:strftime, "%Y/%m/%d")
  end
end
