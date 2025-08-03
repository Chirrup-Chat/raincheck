require 'sinatra'
require 'json'
require 'dotenv/load'

# Load service classes
require_relative 'app/services/voice_caller'
require_relative 'app/services/vapi_integration'
require_relative 'app/services/call_logger'
require_relative 'app/services/weather_monitor'
require_relative 'app/services/cancellation_decider'
require_relative 'app/services/availability_finder'
require_relative 'app/services/fareharbor_client'

get '/' do
  send_file File.join(settings.public_folder, 'index.html')
end

# Voice API endpoints
post '/voice/call' do
  content_type :json
  
  begin
    data = JSON.parse(request.body.read)
    customer_name = data['customer_name']
    phone_number = data['phone_number']
    tour_date = data['tour_date']
    alternative_dates = data['alternative_dates']
    
    voice_caller = VoiceCaller.new
    result = voice_caller.make_call(customer_name, phone_number, tour_date, alternative_dates)
    
    { success: true, call_id: result }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

get '/voice/status/:call_id' do
  content_type :json
  
  begin
    vapi = VapiIntegration.new
    status = vapi.get_call_status(params[:call_id])
    
    { call_id: params[:call_id], status: status }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# Dashboard endpoint for call logs
get '/voice/logs' do
  content_type :json
  
  begin
    logger = CallLogger.new
    logs = logger.get_call_logs
    stats = logger.get_call_stats
    
    { logs: logs, stats: stats }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# Calendar status endpoint for UI integration
get '/cancellation/calendar/status' do
  content_type :json
  
  begin
    # Calendar data for UI integration
    calendar_data = {
      current_date: Time.now.strftime('%Y-%m-%d'),
      upcoming_tours: [
        { date: '2025-08-03', tour_count: 15, revenue: 3750, weather_risk: 'high' },
        { date: '2025-08-04', tour_count: 12, revenue: 3000, weather_risk: 'low' },
        { date: '2025-08-05', tour_count: 18, revenue: 4500, weather_risk: 'medium' }
      ],
      cancellation_types: ['single_tour', 'full_day', 'date_range'],
      manual_override_enabled: true
    }
    
    calendar_data.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# Manual cancellation endpoint
post '/cancellation/manual' do
  content_type :json
  
  begin
    data = JSON.parse(request.body.read)
    cancellation_type = data['type'] || 'full_day' # single_tour, full_day, date_range
    selected_date = data['date'] || 'Saturday, August 3rd'
    reason = data['reason'] || 'Weather conditions unsafe for tours'
    
    # Process cancellation decision
    affected_bookings = [
      { id: 1, customer_name: 'John Smith', date: selected_date, party_size: 4, is_vip: false },
      { id: 2, customer_name: 'Sarah Johnson', date: selected_date, party_size: 2, is_vip: true, phone: '+15550123' },
      { id: 3, customer_name: 'Customer VIP', date: selected_date, party_size: 3, is_vip: true, phone: '+15551234' }
    ]
    
    # Generate rebooking options
    rebooking_options = affected_bookings.map do |booking|
      { 
        customer: booking[:customer_name], 
        options: [
          { date: 'Sunday, August 4th', time: '10:00 AM', availability: 'Available' },
          { date: 'Monday, August 5th', time: '2:00 PM', availability: 'Available' }
        ]
      }
    end
    
    # Automatically trigger VIP calls
    vip_calls_initiated = []
    affected_bookings.each do |booking|
      if booking[:is_vip] == true && booking[:phone]
        begin
          vip_customer = {
            name: booking[:customer_name],
            phone: booking[:phone],
            original_date: selected_date,
            alternatives: ['Sunday, August 4th at 10:00 AM', 'Monday, August 5th at 2:00 PM'],
            is_vip: true,
            booking_id: "CANCEL-#{booking[:id]}"
          }
          
          voice_caller = VoiceCaller.new
          call_id = voice_caller.make_vip_call(vip_customer)
          
          vip_calls_initiated << {
            customer: booking[:customer_name],
            phone: booking[:phone],
            call_id: call_id,
            status: 'initiated'
          }
          
          puts "📞 VIP call initiated to #{booking[:customer_name]} at #{booking[:phone]}"
        rescue => e
          puts "⚠️  VIP call failed for #{booking[:customer_name]}: #{e.message}"
          vip_calls_initiated << {
            customer: booking[:customer_name],
            phone: booking[:phone],
            call_id: nil,
            status: 'failed',
            error: e.message
          }
        end
      end
    end
    
    {
      success: true,
      cancellation_type: cancellation_type,
      manual_cancellation: true,
      selected_date: selected_date,
      reason: reason,
      affected_bookings: affected_bookings.length,
      vip_customers: affected_bookings.select { |b| b[:is_vip] == true }.length,
      rebooking_options: rebooking_options,
      vip_calls_initiated: vip_calls_initiated,
      next_action: "VIP calls initiated, SMS notifications will follow"
    }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# Weather monitoring endpoints
post '/weather/trigger' do
  content_type :json
  
  begin
    decider = CancellationDecider.new
    result = decider.check_and_decide
    
    if result[:should_cancel]
      # Trigger rebooking flow
      finder = AvailabilityFinder.new
      mock_bookings = [
        { id: 1, customer_name: 'John Smith', date: result[:date], party_size: 4, is_vip: false },
        { id: 2, customer_name: 'Sarah Johnson', date: result[:date], party_size: 2, is_vip: true },
        { id: 3, customer_name: 'Customer VIP', date: result[:date], party_size: 3, is_vip: true, phone: '+15551234' }
      ]
      
      rebooking_options = finder.find_rebooking_options(mock_bookings)
      
      {
        success: true,
        cancellation_triggered: true,
        reason: result[:reason],
        affected_bookings: mock_bookings.length,
        rebooking_options: rebooking_options
      }.to_json
    else
      {
        success: true,
        cancellation_triggered: false,
        conditions: result[:conditions]
      }.to_json
    end
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

get '/weather/status' do
  content_type :json
  
  begin
    decider = CancellationDecider.new
    summary = decider.get_latest_conditions_summary
    
    { weather_status: summary }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# FareHarbor availability endpoints  
get '/fareharbor/availability' do
  content_type :json
  
  begin
    client = FareHarborClient.new
    tours = client.get_available_tours
    
    { availability: tours }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

get '/fareharbor/status' do
  content_type :json
  
  begin
    client = FareHarborClient.new
    status = client.circuit_breaker_status
    
    { fareharbor_status: status }.to_json
  rescue => e
    status 500
    { error: e.message }.to_json
  end
end

# Vapi tool endpoints for voice AI integration
post '/vapi/check-availability' do
  content_type :json
  
  begin
    # Parse request from Vapi
    request_data = JSON.parse(request.body.read)
    
    # Extract parameters from Vapi request
    date = request_data['date'] || 'tomorrow'
    party_size = request_data['party_size'] || 2
    
    # Use FareHarbor availability finder
    finder = AvailabilityFinder.new
    
    # Get availability for voice calls (simplified format)
    mock_booking = {
      date: 'Saturday, August 3rd',
      party_size: party_size,
      customer_name: 'Vapi Caller'
    }
    
    availability = finder.get_voice_call_availability(mock_booking)
    
    # Format response for natural speech
    if availability.empty?
      response_text = "I'm checking our system... Unfortunately, I don't see any availability for #{date} for #{party_size} people."
    else
      # Build natural language response
      options = availability.take(3).map do |slot|
        "#{slot[:date]} at #{slot[:time]}"
      end
      
      response_text = "I have #{availability.length} options available. The best ones are: #{options.join(', ')}. "
      response_text += "Each tour is #{availability.first[:price]} per person and lasts about an hour."
    end
    
    {
      success: true,
      availability_count: availability.length,
      response_text: response_text,
      available_slots: availability.take(3),
      raw_data: availability
    }.to_json
    
  rescue => e
    status 500
    {
      success: false,
      error: e.message,
      response_text: "I'm having trouble checking availability right now. Let me try another way."
    }.to_json
  end
end

post '/vapi/weather-check' do
  content_type :json
  
  begin
    # Parse request from Vapi
    request_data = JSON.parse(request.body.read)
    
    # Extract parameters
    date_requested = request_data['date'] || 'today'
    check_type = request_data['check_type'] || 'general' # general, tour_conditions, forecast
    
    # Get weather data
    weather_monitor = WeatherMonitor.new
    
    case check_type
    when 'tour_conditions'
      # Check if conditions are safe for tours
      decider = CancellationDecider.new
      conditions = decider.get_latest_conditions_summary
      forecast = weather_monitor.seven_day_forecast
      
      # Find the requested day in forecast
      if date_requested == 'tomorrow'
        tomorrow_forecast = forecast[:days][1] if forecast[:days] && forecast[:days][1]
        if tomorrow_forecast
          response_text = "Tomorrow's conditions look #{tomorrow_forecast[:conditions][:wave_height] < 4 ? 'great' : 'challenging'} for tours. "
          response_text += "We're expecting #{tomorrow_forecast[:conditions][:description]} with #{tomorrow_forecast[:conditions][:wave_height]} foot waves. "
          response_text += tomorrow_forecast[:conditions][:wave_height] < 4 ? "Perfect for viewing marine life!" : "We might need to reschedule for safety."
        else
          response_text = weather_monitor.conversational_weather_summary('tomorrow')
        end
      else
        response_text = weather_monitor.conversational_weather_summary(date_requested)
      end
      
    when 'forecast'
      # Get multi-day forecast
      forecast = weather_monitor.seven_day_forecast
      response_text = "Here's the weather forecast for the next few days: "
      
      forecast[:days].take(3).each do |day|
        conditions = day[:conditions]
        response_text += "#{day[:date]} will have #{conditions[:description]} with #{conditions[:wave_height]} foot waves. "
      end
      
    else
      # General weather summary
      response_text = weather_monitor.conversational_weather_summary(date_requested)
    end
    
    {
      success: true,
      date_requested: date_requested,
      check_type: check_type,
      response_text: response_text,
      safe_for_tours: check_type == 'tour_conditions' ? (response_text.include?('great') || response_text.include?('perfect')) : nil
    }.to_json
    
  rescue => e
    status 500
    {
      success: false,
      error: e.message,
      response_text: "I'm having trouble checking the weather right now, but I can still help you with rebooking."
    }.to_json
  end
end