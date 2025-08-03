require 'net/http'
require 'json'
require 'yaml'
require 'date'

class WeatherMonitor
  WAIKIKI_LAT = 21.2762
  WAIKIKI_LON = -157.8240
  
  def initialize
    @config = load_config
    @api_key = ENV['AMBEE_API_KEY']
    @demo_mode = @api_key.nil? || @api_key.empty? || @api_key == 'your_ambee_api_key_here'
    
    if @demo_mode
      puts "⚠ Weather Agent running in DEMO MODE (no API key) - using mock data"
    end
  end
  
  def current_conditions
    weather_data = fetch_weather_data
    marine_data = fetch_marine_data
    
    {
      timestamp: Time.now,
      location: "Waikiki, Honolulu, Hawaii",
      weather: parse_weather_response(weather_data),
      marine: parse_marine_response(marine_data),
      raw_data: {
        weather: weather_data,
        marine: marine_data
      }
    }
  rescue => e
    puts "Error fetching weather data: #{e.message}"
    nil
  end
  
  def safe_for_tours?
    conditions = current_conditions
    return false unless conditions
    
    weather = conditions[:weather]
    marine = conditions[:marine]
    
    # Check each safety threshold
    wind_safe = weather[:wind_speed] <= 25
    wave_safe = marine[:wave_height] <= 6.0
    visibility_safe = weather[:visibility] >= 1.0
    no_storm_warning = !marine[:storm_warning]
    
    wind_safe && wave_safe && visibility_safe && no_storm_warning
  end
  
  def detailed_safety_status
    conditions = current_conditions
    return { safe: false, reason: "Unable to fetch weather data" } unless conditions
    
    weather = conditions[:weather]
    marine = conditions[:marine]
    
    issues = []
    
    issues << "High winds: #{weather[:wind_speed]} mph (limit: 25 mph)" if weather[:wind_speed] > 25
    issues << "High waves: #{marine[:wave_height]} ft (limit: 6 ft)" if marine[:wave_height] > 6.0
    issues << "Poor visibility: #{weather[:visibility]} miles (limit: 1 mile)" if weather[:visibility] < 1.0
    issues << "Storm warning active" if marine[:storm_warning]
    
    {
      safe: issues.empty?,
      conditions: conditions,
      issues: issues,
      checked_at: Time.now
    }
  end
  
  def seven_day_forecast
    forecast_days = []
    
    (0..6).each do |day_offset|
      date = Date.today + day_offset
      
      # Try live API first if not in demo mode, fall back to mock data
      forecast_data = if @demo_mode
        generate_mock_forecast_data(day_offset)
      else
        live_data = fetch_forecast_data(date)
        live_data || generate_mock_forecast_data(day_offset)  # Fallback to mock if API fails
      end
      
      weather_data = parse_forecast_weather(forecast_data)
      marine_data = parse_forecast_marine(forecast_data)
      
      forecast_days << {
        date: date,
        day_name: date.strftime('%A'),
        weather: weather_data,
        marine: marine_data,
        safe_for_tours: evaluate_forecast_safety(forecast_data),
        raw_data: forecast_data
      }
    end
    
    {
      location: "Waikiki, Honolulu, Hawaii",
      generated_at: Time.now,
      forecast: forecast_days
    }
  end
  
  def conversational_weather_summary(days: 3)
    forecast = seven_day_forecast
    today = forecast[:forecast][0]
    tomorrow = forecast[:forecast][1]
    
    # Current conditions summary
    current = today[:weather]
    marine = today[:marine]
    
    summary = []
    
    # Today's conditions
    if today[:safe_for_tours]
      summary << "Today looks great for Glass Bottom Boat tours! "
      summary << "We have #{describe_wind(current[:wind_speed])}, #{describe_waves(marine[:wave_height])}, "
      summary << "and #{describe_visibility(current[:visibility])}."
    else
      summary << "Unfortunately, today's conditions aren't ideal for tours. "
      issues = get_weather_issues(current, marine)
      summary << "We're seeing #{issues.join(' and ')}."
    end
    
    # Tomorrow's outlook
    tomorrow_weather = tomorrow[:weather]
    tomorrow_marine = tomorrow[:marine]
    
    summary << "\n\nFor tomorrow (#{tomorrow[:day_name]}), "
    if tomorrow[:safe_for_tours]
      summary << "conditions look much better! "
      summary << "We're expecting #{describe_wind(tomorrow_weather[:wind_speed])}, "
      summary << "#{describe_waves(tomorrow_marine[:wave_height])}, and #{describe_visibility(tomorrow_weather[:visibility])}. "
      summary << "Perfect weather for exploring the underwater world!"
    else
      summary << "we're still watching some weather concerns. "
      issues = get_weather_issues(tomorrow_weather, tomorrow_marine)
      summary << "The forecast shows #{issues.join(' and ')}."
    end
    
    # Extended outlook if requested
    if days > 2
      safe_days = forecast[:forecast][2..(days-1)].select { |day| day[:safe_for_tours] }
      if safe_days.any?
        day_names = safe_days.map { |day| day[:day_name] }.join(', ')
        summary << "\n\nLooking further ahead, #{day_names} #{safe_days.length == 1 ? 'looks' : 'look'} promising for rebooking options."
      else
        summary << "\n\nThe extended forecast shows continued challenging conditions through #{forecast[:forecast][days-1][:day_name]}."
      end
    end
    
    summary.join
  end
  
  def weather_context_for_voice_ai
    current_status = detailed_safety_status
    forecast = seven_day_forecast
    
    {
      current_conditions: {
        safe: current_status[:safe],
        temperature: current_status.dig(:conditions, :weather, :temperature),
        wind_speed: current_status.dig(:conditions, :weather, :wind_speed),
        wave_height: current_status.dig(:conditions, :marine, :wave_height),
        visibility: current_status.dig(:conditions, :weather, :visibility),
        issues: current_status[:issues]
      },
      conversational_summary: conversational_weather_summary(days: 3),
      next_safe_days: forecast[:forecast].select { |day| day[:safe_for_tours] }.first(3).map do |day|
        {
          date: day[:date].strftime('%A, %B %d'),
          conditions: "#{describe_wind(day[:weather][:wind_speed])}, #{describe_waves(day[:marine][:wave_height])}"
        }
      end,
      rebooking_recommendations: generate_rebooking_weather_advice(forecast)
    }
  end
  
  private
  
  def load_config
    config_path = File.join(File.dirname(__FILE__), '..', '..', 'config', 'composio.yml')
    YAML.load_file(config_path)[ENV['RAILS_ENV'] || 'development']
  rescue
    # Fallback config if file doesn't exist
    {
      'ambee' => {
        'endpoints' => {
          'current_weather' => 'https://api.ambeedata.com/weather/latest/by-lat-lng',
          'marine_data' => 'https://api.ambeedata.com/weather/marine/latest/by-lat-lng'
        },
        'timeout' => 30
      }
    }
  end
  
  def fetch_weather_data
    return generate_mock_weather_data if @demo_mode
    
    url = "#{@config['ambee']['endpoints']['current_weather']}?lat=#{WAIKIKI_LAT}&lng=#{WAIKIKI_LON}"
    make_api_request(url)
  end
  
  def fetch_marine_data
    return generate_mock_marine_data if @demo_mode
    
    url = "#{@config['ambee']['endpoints']['marine_data']}?lat=#{WAIKIKI_LAT}&lng=#{WAIKIKI_LON}"
    make_api_request(url)
  end
  
  def make_api_request(url)
    uri = URI(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = @config['ambee']['timeout'] || 30
    
    request = Net::HTTP::Get.new(uri)
    request['x-api-key'] = @api_key
    request['Content-Type'] = 'application/json'
    
    response = http.request(request)
    
    if response.code.to_i == 200
      JSON.parse(response.body)
    else
      puts "API request failed with status #{response.code}: #{response.body}"
      nil
    end
  end
  
  def parse_weather_response(data)
    return default_weather_data unless data && data['data']
    
    weather_data = data['data']
    
    {
      temperature: weather_data['temperature']&.to_f || 0.0,
      humidity: weather_data['humidity']&.to_f || 0.0,
      wind_speed: weather_data['windSpeed']&.to_f || 0.0,
      wind_direction: weather_data['windDirection']&.to_f || 0.0,
      visibility: weather_data['visibility']&.to_f || 10.0,
      pressure: weather_data['pressure']&.to_f || 1013.25,
      description: weather_data['summary'] || 'Unknown'
    }
  end
  
  def parse_marine_response(data)
    return default_marine_data unless data && data['data']
    
    marine_data = data['data']
    
    {
      wave_height: marine_data['swellHeight']&.to_f || 0.0,
      wave_period: marine_data['swellPeriod']&.to_f || 0.0,
      wave_direction: marine_data['swellDirection']&.to_f || 0.0,
      water_temperature: marine_data['waterTemperature']&.to_f || 0.0,
      storm_warning: check_storm_warnings(marine_data)
    }
  end
  
  def check_storm_warnings(marine_data)
    # Check for various storm warning indicators
    warnings = marine_data['warnings'] || []
    alerts = marine_data['alerts'] || []
    
    warning_keywords = ['storm', 'warning', 'advisory', 'watch', 'severe']
    
    all_text = [warnings, alerts, marine_data['conditions']].flatten.compact.join(' ').downcase
    warning_keywords.any? { |keyword| all_text.include?(keyword) }
  end
  
  def default_weather_data
    {
      temperature: 0.0,
      humidity: 0.0,
      wind_speed: 0.0,
      wind_direction: 0.0,
      visibility: 10.0,
      pressure: 1013.25,
      description: 'Data unavailable'
    }
  end
  
  def default_marine_data
    {
      wave_height: 0.0,
      wave_period: 0.0,
      wave_direction: 0.0,
      water_temperature: 0.0,
      storm_warning: false
    }
  end
  
  def fetch_forecast_data(date)
    # In real implementation, this would call Ambee forecast API
    # For now, return nil to trigger mock data generation
    nil
  end
  
  def generate_mock_forecast_data(day_offset)
    # Generate realistic forecast data that varies by day
    base_seed = day_offset * 13 + Time.now.day  # Deterministic but varied
    srand(base_seed)
    
    # Simulate weather patterns - generally good conditions with occasional bad weather
    severe_weather_chance = day_offset == 2 ? 0.7 : 0.2  # Day 2 is usually stormy for demo
    
    if rand < severe_weather_chance
      # Stormy conditions
      {
        'data' => {
          'temperature' => 75 + rand(8),
          'humidity' => 80 + rand(15),
          'windSpeed' => 28 + rand(12),     # High winds
          'windDirection' => 45 + rand(90),
          'visibility' => 0.5 + rand(1.5),  # Poor visibility
          'pressure' => 1005 + rand(15),
          'summary' => ['Stormy weather', 'High winds and rough seas', 'Severe marine conditions'].sample
        },
        'marine' => {
          'swellHeight' => 7 + rand(5),     # High waves
          'swellPeriod' => 6 + rand(4),
          'swellDirection' => 180 + rand(90),
          'waterTemperature' => 76 + rand(4),
          'warnings' => ['High surf advisory', 'Small craft warning'],
          'conditions' => 'dangerous'
        }
      }
    else
      # Good conditions
      {
        'data' => {
          'temperature' => 78 + rand(6),
          'humidity' => 65 + rand(20),
          'windSpeed' => 10 + rand(12),     # Moderate winds
          'windDirection' => 60 + rand(45),
          'visibility' => 5 + rand(5),      # Good visibility
          'pressure' => 1015 + rand(10),
          'summary' => ['Partly cloudy', 'Clear skies', 'Perfect conditions', 'Light trade winds'].sample
        },
        'marine' => {
          'swellHeight' => 2 + rand(3),     # Calm to moderate waves
          'swellPeriod' => 8 + rand(6),
          'swellDirection' => 180 + rand(60),
          'waterTemperature' => 78 + rand(3),
          'warnings' => [],
          'conditions' => 'calm'
        }
      }
    end
  end
  
  def parse_forecast_weather(data)
    return default_weather_data unless data && data['data']
    
    weather_data = data['data']
    
    {
      temperature: weather_data['temperature']&.to_f || 78.0,
      humidity: weather_data['humidity']&.to_f || 70.0,
      wind_speed: weather_data['windSpeed']&.to_f || 15.0,
      wind_direction: weather_data['windDirection']&.to_f || 75.0,
      visibility: weather_data['visibility']&.to_f || 8.0,
      pressure: weather_data['pressure']&.to_f || 1015.0,
      description: weather_data['summary'] || 'Partly cloudy'
    }
  end
  
  def parse_forecast_marine(data)
    # Handle both current weather structure and forecast structure
    marine_source = data && (data['marine'] || data)
    return default_marine_data unless marine_source
    
    {
      wave_height: marine_source['swellHeight']&.to_f || marine_source[:wave_height] || 3.0,
      wave_period: marine_source['swellPeriod']&.to_f || marine_source[:wave_period] || 10.0,
      wave_direction: marine_source['swellDirection']&.to_f || marine_source[:wave_direction] || 200.0,
      water_temperature: marine_source['waterTemperature']&.to_f || marine_source[:water_temperature] || 78.0,
      storm_warning: (marine_source['warnings'] || marine_source[:warnings] || []).any? || 
                     marine_source['conditions'] == 'dangerous' || 
                     marine_source[:conditions] == 'dangerous'
    }
  end
  
  def evaluate_forecast_safety(data)
    weather = parse_forecast_weather(data)
    marine = parse_forecast_marine(data)
    
    wind_safe = weather[:wind_speed] <= 25
    wave_safe = marine[:wave_height] <= 6.0
    visibility_safe = weather[:visibility] >= 1.0
    no_storm = !marine[:storm_warning]
    
    wind_safe && wave_safe && visibility_safe && no_storm
  end
  
  def describe_wind(wind_speed)
    case wind_speed
    when 0..10
      "light winds (#{wind_speed.round(1)} mph)"
    when 10..20
      "pleasant trade winds (#{wind_speed.round(1)} mph)"
    when 20..25
      "moderate winds (#{wind_speed.round(1)} mph)"
    else
      "strong winds (#{wind_speed.round(1)} mph)"
    end
  end
  
  def describe_waves(wave_height)
    case wave_height
    when 0..2
      "calm seas (#{wave_height.round(1)} ft waves)"
    when 2..4
      "gentle waves (#{wave_height.round(1)} ft)"
    when 4..6
      "moderate swells (#{wave_height.round(1)} ft)"
    else
      "high surf (#{wave_height.round(1)} ft waves)"
    end
  end
  
  def describe_visibility(visibility)
    case visibility
    when 0..1
      "limited visibility (#{visibility.round(1)} miles)"
    when 1..3
      "reduced visibility (#{visibility.round(1)} miles)"
    when 3..8
      "good visibility (#{visibility.round(1)} miles)"
    else
      "excellent visibility (#{visibility.round(1)} miles)"
    end
  end
  
  def get_weather_issues(weather, marine)
    issues = []
    issues << "gusty winds" if weather[:wind_speed] > 25
    issues << "rough seas" if marine[:wave_height] > 6
    issues << "limited visibility" if weather[:visibility] < 1
    issues << "storm warnings" if marine[:storm_warning]
    issues
  end
  
  def generate_rebooking_weather_advice(forecast)
    safe_days = forecast[:forecast].select { |day| day[:safe_for_tours] }
    
    if safe_days.length >= 3
      "Great news! We have several beautiful days coming up perfect for your Glass Bottom Boat experience."
    elsif safe_days.length >= 1
      best_day = safe_days.first
      "#{best_day[:day_name]} looks perfect for your rescheduled tour with #{describe_wind(best_day[:weather][:wind_speed])} and #{describe_waves(best_day[:marine][:wave_height])}."
    else
      "We're monitoring the weather closely and will notify you as soon as conditions improve for the best possible experience."
    end
  end

  def generate_mock_weather_data
    # Generate realistic Waikiki weather conditions for demo
    # Vary conditions based on time to simulate changing weather
    time_factor = (Time.now.hour % 12) / 12.0
    
    base_conditions = {
      'data' => {
        'temperature' => 78 + (time_factor * 6),  # 78-84°F
        'humidity' => 65 + (time_factor * 20),     # 65-85%
        'windSpeed' => 12 + (time_factor * 18),    # 12-30 mph (sometimes over threshold)
        'windDirection' => 75 + (time_factor * 30), # Trade winds direction
        'visibility' => 8 - (time_factor * 6),     # 2-8 miles (sometimes under threshold)
        'pressure' => 1015 + (time_factor * 10),   # Normal pressure range
        'summary' => time_factor > 0.7 ? 'Stormy conditions' : 'Partly cloudy'
      }
    }
    
    # Simulate severe weather 30% of the time for demo purposes
    if rand < 0.3
      base_conditions['data']['windSpeed'] = 28 + rand(10)  # High winds
      base_conditions['data']['visibility'] = 0.5 + rand(1) # Poor visibility
      base_conditions['data']['summary'] = 'Severe weather warning'
    end
    
    base_conditions
  end
  
  def generate_mock_marine_data
    # Generate realistic marine conditions for Waikiki
    time_factor = (Time.now.hour % 12) / 12.0
    
    base_conditions = {
      'data' => {
        'swellHeight' => 2 + (time_factor * 6),    # 2-8 feet (sometimes over threshold)
        'swellPeriod' => 8 + (time_factor * 6),    # 8-14 seconds
        'swellDirection' => 180 + (time_factor * 60), # South to southwest swells
        'waterTemperature' => 76 + (time_factor * 4), # 76-80°F
        'warnings' => [],
        'alerts' => [],
        'conditions' => time_factor > 0.7 ? 'rough seas' : 'calm'
      }
    }
    
    # Simulate dangerous marine conditions 30% of the time for demo
    if rand < 0.3
      base_conditions['data']['swellHeight'] = 7 + rand(4)  # High waves
      base_conditions['data']['warnings'] = ['Small craft advisory', 'High surf warning']
      base_conditions['data']['conditions'] = 'severe marine warning'
    end
    
    base_conditions
  end
end