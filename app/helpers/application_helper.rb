module ApplicationHelper
  def team_label(team)
    label = "Team ##{team.number}"
    label += " – #{team[:name]}" if team.custom_name?
    label
  end

  def admin_tool(class_name: "", element: "div", **options, &block)
    return unless current_user&.admin?
    concat content_tag(element, class: "admin-tool #{class_name}", **options, &block)
  end

  def number_to_words(number)
    return nil if number.blank?

    number = number.to_i

    words = {
      1 => "One",
      2 => "Two",
      3 => "Three",
      4 => "Four",
      5 => "Five",
      6 => "Six",
      7 => "Seven",
      8 => "Eight",
      9 => "Nine",
      10 => "Ten",
      11 => "Eleven",
      12 => "Twelve",
      13 => "Thirteen",
      14 => "Fourteen",
      15 => "Fifteen",
      16 => "Sixteen",
      17 => "Seventeen",
      18 => "Eighteen",
      19 => "Nineteen",
      20 => "Twenty"
    }

    words[number] || number.to_s
  end
end
