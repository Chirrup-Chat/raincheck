require_relative 'weather_monitor'

class CancellationDecider
  
  def initialize
    @weather_monitor = WeatherMonitor.new
    @decisions = []
  end
  
  def check_and_decide
    safety_status = @weather_monitor.detailed_safety_status
    
    decision = {
      timestamp: Time.now,
      safe_for_tours: safety_status[:safe],
      weather_conditions: safety_status[:conditions],
      safety_issues: safety_status[:issues],
      recommendation: determine_recommendation(safety_status),
      decision_id: generate_decision_id
    }
    
    @decisions << decision
    log_decision(decision)
    
    decision
  end
  
  def should_cancel_tours?
    latest_decision = check_and_decide
    !latest_decision[:safe_for_tours]
  end
  
  def get_cancellation_reason
    latest_decision = @decisions.last || check_and_decide
    
    return "Tours are safe to proceed" if latest_decision[:safe_for_tours]
    
    issues = latest_decision[:safety_issues]
    primary_issue = issues.first
    
    if issues.length == 1
      "Due to #{primary_issue.downcase}, Glass Bottom Boat tours have been cancelled for safety."
    else
      "Due to multiple weather concerns (#{issues.join(', ').downcase}), Glass Bottom Boat tours have been cancelled for safety."
    end
  end
  
  def get_latest_conditions_summary
    latest_decision = @decisions.last || check_and_decide
    conditions = latest_decision[:weather_conditions]
    
    return "Weather data unavailable" unless conditions
    
    weather = conditions[:weather]
    marine = conditions[:marine]
    
    summary = []
    summary << "Temperature: #{weather[:temperature].round(1)}°F"
    summary << "Wind: #{weather[:wind_speed].round(1)} mph"
    summary << "Waves: #{marine[:wave_height].round(1)} ft"
    summary << "Visibility: #{weather[:visibility].round(1)} miles"
    summary << "Storm Warning: #{marine[:storm_warning] ? 'Yes' : 'No'}"
    
    summary.join(" | ")
  end
  
  def get_decision_history(limit: 10)
    @decisions.last(limit)
  end
  
  def clear_old_decisions(hours_to_keep: 24)
    cutoff_time = Time.now - (hours_to_keep * 3600)
    @decisions.reject! { |decision| decision[:timestamp] < cutoff_time }
  end
  
  def force_cancellation(reason: "Manual override")
    forced_decision = {
      timestamp: Time.now,
      safe_for_tours: false,
      weather_conditions: @weather_monitor.current_conditions,
      safety_issues: [reason],
      recommendation: "CANCEL - Manual Override",
      decision_id: generate_decision_id,
      manual_override: true
    }
    
    @decisions << forced_decision
    log_decision(forced_decision)
    
    forced_decision
  end
  
  def force_approval(reason: "Manual override")
    forced_decision = {
      timestamp: Time.now,
      safe_for_tours: true,
      weather_conditions: @weather_monitor.current_conditions,
      safety_issues: [],
      recommendation: "PROCEED - Manual Override",
      decision_id: generate_decision_id,
      manual_override: true,
      override_reason: reason
    }
    
    @decisions << forced_decision
    log_decision(forced_decision)
    
    forced_decision
  end
  
  def manual_cancellation(options = {})
    scope = options[:scope] || 'single_tour'  # 'single_tour', 'full_day', 'date_range'
    start_date = options[:start_date] || Date.today
    end_date = options[:end_date] || start_date
    reason = options[:reason] || "Manual cancellation by staff"
    
    current_conditions = @weather_monitor.current_conditions
    forecast_data = @weather_monitor.seven_day_forecast if scope != 'single_tour'
    
    manual_decision = {
      timestamp: Time.now,
      safe_for_tours: false,
      weather_conditions: current_conditions,
      forecast_data: forecast_data,
      safety_issues: [reason],
      recommendation: "CANCEL - Manual Override",
      decision_id: generate_decision_id,
      manual_override: true,
      cancellation_scope: scope,
      affected_dates: generate_affected_dates(scope, start_date, end_date),
      override_reason: reason
    }
    
    @decisions << manual_decision
    log_manual_cancellation(manual_decision)
    
    manual_decision
  end
  
  def get_manual_cancellation_reason(decision = nil)
    decision ||= @decisions.last
    
    return "No recent cancellation decision found" unless decision
    return "Tours are proceeding as scheduled" if decision[:safe_for_tours]
    
    scope = decision[:cancellation_scope] || 'single_tour'
    dates = decision[:affected_dates] || []
    reason = decision[:override_reason] || "operational reasons"
    
    case scope
    when 'single_tour'
      "Due to #{reason.downcase}, the selected Glass Bottom Boat tour has been cancelled for safety and will be rescheduled."
    when 'full_day'
      date_str = dates.first&.strftime('%A, %B %d') || 'the selected date'
      "Due to #{reason.downcase}, all Glass Bottom Boat tours on #{date_str} have been cancelled and will be rescheduled."
    when 'date_range'
      if dates.length <= 2
        date_range = dates.map { |d| d.strftime('%B %d') }.join(' through ')
      else
        date_range = "#{dates.first.strftime('%B %d')} through #{dates.last.strftime('%B %d')}"
      end
      "Due to #{reason.downcase}, all Glass Bottom Boat tours from #{date_range} have been cancelled and will be rescheduled."
    else
      "Due to #{reason.downcase}, Glass Bottom Boat tours have been cancelled for safety and will be rescheduled."
    end
  end
  
  def get_weather_forecast_summary(days: 7)
    @weather_monitor.conversational_weather_summary(days: days)
  end
  
  def get_voice_ai_context
    @weather_monitor.weather_context_for_voice_ai
  end
  
  private
  
  def determine_recommendation(safety_status)
    return "CANCEL" unless safety_status[:safe]
    
    conditions = safety_status[:conditions]
    return "PROCEED" unless conditions
    
    weather = conditions[:weather]
    marine = conditions[:marine]
    
    # Check for marginal conditions that might warrant caution
    marginal_conditions = []
    
    marginal_conditions << "gusty winds" if weather[:wind_speed] > 20
    marginal_conditions << "moderate waves" if marine[:wave_height] > 4.0
    marginal_conditions << "reduced visibility" if weather[:visibility] < 2.0
    
    if marginal_conditions.any?
      "PROCEED WITH CAUTION - #{marginal_conditions.join(', ')}"
    else
      "PROCEED - Good conditions"
    end
  end
  
  def generate_decision_id
    "DEC_#{Time.now.strftime('%Y%m%d_%H%M%S')}_#{rand(1000..9999)}"
  end
  
  def log_decision(decision)
    status = decision[:safe_for_tours] ? "SAFE" : "UNSAFE"
    manual = decision[:manual_override] ? " (MANUAL)" : ""
    
    puts "[#{decision[:timestamp]}] DECISION #{decision[:decision_id]}: #{status}#{manual}"
    puts "  Recommendation: #{decision[:recommendation]}"
    
    if decision[:safety_issues].any?
      puts "  Issues: #{decision[:safety_issues].join(', ')}"
    end
    
    if decision[:weather_conditions]
      conditions = decision[:weather_conditions]
      weather = conditions[:weather]
      marine = conditions[:marine]
      
      puts "  Conditions: Wind #{weather[:wind_speed]}mph | Waves #{marine[:wave_height]}ft | Visibility #{weather[:visibility]}mi"
    end
    
    puts "  ---"
  end
  
  def log_manual_cancellation(decision)
    scope = decision[:cancellation_scope]
    dates = decision[:affected_dates]
    reason = decision[:override_reason]
    
    puts "[#{decision[:timestamp]}] MANUAL CANCELLATION #{decision[:decision_id]}"
    puts "  Scope: #{scope.upcase.gsub('_', ' ')}"
    puts "  Reason: #{reason}"
    
    if dates && dates.any?
      if dates.length == 1
        puts "  Date: #{dates.first.strftime('%A, %B %d, %Y')}"
      else
        puts "  Date Range: #{dates.first.strftime('%B %d')} - #{dates.last.strftime('%B %d, %Y')}"
      end
    end
    
    puts "  ---"
  end
  
  def generate_affected_dates(scope, start_date, end_date)
    case scope
    when 'single_tour'
      [start_date]
    when 'full_day'
      [start_date]
    when 'date_range'
      (start_date..end_date).to_a
    else
      [start_date]
    end
  end
end