require 'net/http'
require 'json'
require 'uri'
require_relative '../../lib/production_logger'
require_relative '../../lib/circuit_breaker_service'

class FareHarborClient
  class APIError < StandardError; end
  class RateLimitError < StandardError; end
  class AuthenticationError < StandardError; end
  class NotFoundError < StandardError; end
  
  def initialize
    @app_key = ENV['FAREHARBOR_APP_KEY']
    @user_key = ENV['FAREHARBOR_USER_API_KEY']
    @shortname = ENV['FAREHARBOR_SHORTNAME'] || 'hawaiiglassbottomboats'
    @base_url = "https://fareharbor.com/api/external/v1/companies/#{@shortname}"
    @last_request_time = Time.now - 1
    @request_count = 0
    @hour_start = Time.now
    @circuit_breaker = FareHarborCircuitBreaker.new
  end
  
  # Get availability for a specific item and date range (for rebooking)
  def get_availabilities_range(item_id, start_date, end_date)
    # Use circuit breaker to protect against cascading failures
    result = @circuit_breaker.execute do
      before_request # Rate limiting
      
      url = "#{@base_url}/items/#{item_id}/minimal/availabilities/"
      params = {
        start_date: start_date,
        end_date: end_date
      }
      
      response = make_request(url, params)
      process_availability_response(response, item_id, "#{start_date} to #{end_date}")
    end
    
    result
  rescue => e
    handle_api_error(e, item_id, "#{start_date} to #{end_date}")
    nil
  end
  
  # Get availability for next 7 days for rebooking
  def get_next_week_availability(item_id, start_date = Date.today)
    end_date = start_date + 7
    get_availabilities_range(item_id, start_date.strftime('%Y-%m-%d'), end_date.strftime('%Y-%m-%d'))
  end
  
  # Get item details
  def get_item_details(item_id)
    before_request # Rate limiting
    
    url = "#{@base_url}/items/#{item_id}/"
    
    begin
      response = make_request(url)
      response
    rescue => e
      handle_api_error(e, item_id, "item details")
      nil
    end
  end
  
  # Get all available tours for Hawaii Glass Bottom Boats
  def get_available_tours
    start_time = Time.now
    
    begin
      # Use circuit breaker for tour loading
      result = @circuit_breaker.execute do
        before_request # Rate limiting
        url = "#{@base_url}/items/"
        make_request(url)
      end
      
      if result
        duration = (Time.now - start_time) * 1000
        response = result
        
        if response && response['items']
          tours = response['items'].map.with_index do |item, index|
            # Handle case where item might not be a hash
            unless item.is_a?(Hash)
              puts "WARNING: Item #{index} is not a hash: #{item.class} - #{item}"
              next({ 'id' => "item_#{index}", 'name' => "Invalid Item #{index}", 'description' => '' })
            end
            
            # Safely extract values with fallbacks
            item_id = item['pk'] || item['id'] || "item_#{index}"
            item_name = item['name'] || "Unknown Tour #{index}"
            item_description = item['headline'] || item['description'] || ''
            
            {
              'id' => item_id.to_s,
              'name' => item_name,
              'description' => item_description
            }
          end.compact
          
          ProductionLogger.log_performance_metric('fareharbor_get_tours', duration, { tour_count: tours.size })
          ProductionLogger.log_fareharbor_api_call('/items/', true, tours)
          
          tours
        else
          ProductionLogger.log_fareharbor_api_call('/items/', false, nil, StandardError.new('Empty response'))
          get_fallback_tours # Use mock data if API fails
        end
      else
        # Circuit breaker returned nil (circuit is open)
        ProductionLogger.log_fareharbor_api_call('/items/', false, nil, StandardError.new('Circuit breaker open'))
        get_fallback_tours # Use mock data
      end
      
    rescue => e
      duration = (Time.now - start_time) * 1000
      ProductionLogger.log_performance_metric('fareharbor_get_tours_failed', duration)
      
      puts "FareHarbor API failed, using fallback tours: #{e.message}" if ENV['DEBUG']
      ProductionLogger.log_error(e, { item_id: 'all_items', fallback: true })
      get_fallback_tours # Use mock data if API fails
    end
  end
  
  # Mock data for Hawaii Glass Bottom Boats when API is unavailable
  def get_fallback_tours
    fallback_tours = [
      { 
        'id' => 'hgbb_001', 
        'name' => '🌅 Morning Glass Bottom Boat Tour',
        'description' => 'Experience the beauty of Waikiki coral reefs through our glass bottom viewing area'
      },
      { 
        'id' => 'hgbb_002', 
        'name' => '🌞 Afternoon Glass Bottom Adventure',
        'description' => 'Perfect afternoon tour with snorkeling and underwater viewing'
      },
      { 
        'id' => 'hgbb_003', 
        'name' => '🌅 Sunset Glass Bottom Experience',
        'description' => 'Magical sunset tour combining reef viewing with Hawaiian sunset'
      },
      { 
        'id' => 'hgbb_004', 
        'name' => '🏝️ Island Hopping Glass Bottom Tour',
        'description' => 'Extended tour with multiple stops and underwater viewing'
      }
    ]
    
    ProductionLogger.logger.warn({
      event: 'fareharbor_fallback_tours',
      message: 'Using fallback Hawaii Glass Bottom Boats tours',
      fallback_count: fallback_tours.size
    }.to_json)
    
    fallback_tours
  end
  
  # Circuit breaker health check and status
  def circuit_breaker_status
    @circuit_breaker.status
  end
  
  def circuit_breaker_health
    @circuit_breaker.health_check
  end
  
  # Reset circuit breaker (for admin recovery)
  def reset_circuit_breaker!
    @circuit_breaker.reset!
  end
  
  private
  
  def make_request(url, params = {})
    uri = URI(url)
    
    # Add authentication and parameters
    query_params = {
      'app-key' => @app_key,
      'user-key' => @user_key
    }.merge(params)
    
    uri.query = URI.encode_www_form(query_params)
    
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 30
    
    request = Net::HTTP::Get.new(uri)
    request['User-Agent'] = 'Raincheck/1.0'
    request['X-FareHarbor-API-App'] = @app_key
    request['X-FareHarbor-API-User'] = @user_key 
    
    puts "FareHarbor API Request: #{uri.path}?#{uri.query}" if ENV['DEBUG']
    
    response = http.request(request)
    
    case response.code.to_i
    when 200
      JSON.parse(response.body)
    when 429
      raise RateLimitError, "Rate limit exceeded"
    when 401, 403
      raise AuthenticationError, "Authentication failed: #{response.body}"
    when 404
      raise NotFoundError, "Resource not found: #{response.body}"
    else
      raise APIError, "HTTP #{response.code}: #{response.body}"
    end
  end
  
  def process_availability_response(response, item_id, date_info)
    return nil unless response && response['availabilities']
    
    puts "Processing FareHarbor response for item #{item_id} on #{date_info}" if ENV['DEBUG']
    puts "Found #{response['availabilities'].length} time slots" if ENV['DEBUG']
    
    # Find time slots with available capacity
    available_slots = response['availabilities'].select do |slot|
      capacity = slot['capacity'] || 0
      booked = slot['customer_count'] || slot['booked'] || 0
      status = slot['availability'] || slot['status'] || 'unavailable'
      
      available = capacity > booked && ['available', 'open'].include?(status.downcase)
      
      puts "  Slot #{slot['start_time']}: capacity=#{capacity}, booked=#{booked}, status=#{status}, available=#{available}" if ENV['DEBUG']
      
      available
    end
    
    if available_slots.empty?
      puts "No available slots found" if ENV['DEBUG']
      return nil
    end
    
    total_capacity = available_slots.sum { |slot| 
      capacity = slot['capacity'] || 0
      booked = slot['customer_count'] || slot['booked'] || 0
      capacity - booked
    }
    
    earliest_time = available_slots.map { |slot| slot['start_time'] }.min
    
    result = {
      'available_capacity' => total_capacity,
      'earliest_time' => earliest_time,
      'time_slots' => available_slots.count,
      'raw_slots' => available_slots
    }
    
    puts "Availability summary: #{total_capacity} spots across #{available_slots.count} time slots" if ENV['DEBUG']
    
    result
  end
  
  def before_request
    # Ensure minimum 0.5 seconds between requests (2 req/sec limit)
    time_since_last = Time.now - @last_request_time
    sleep(0.6 - time_since_last) if time_since_last < 0.6
    
    # Reset hourly counter if needed
    if Time.now - @hour_start >= 3600
      @request_count = 0
      @hour_start = Time.now
    end
    
    # Check hourly limit (1000 req/hour)
    if @request_count >= 950  # Leave some buffer
      wait_time = 3600 - (Time.now - @hour_start)
      if wait_time > 0
        puts "Approaching hourly rate limit, waiting #{wait_time.to_i} seconds"
        sleep(wait_time)
        @request_count = 0
        @hour_start = Time.now
      end
    end
    
    @request_count += 1
    @last_request_time = Time.now
    
    puts "FareHarbor rate limit status: #{@request_count} requests this hour" if ENV['DEBUG']
  end
  
  def handle_api_error(error, item_id, date_info)
    puts "FareHarbor API error for item #{item_id} on #{date_info}: #{error.class} - #{error.message}"
    
    case error
    when RateLimitError
      puts "Rate limit exceeded, will retry later"
      
    when AuthenticationError
      puts "Authentication failed - check FareHarbor API credentials"
      
    when NotFoundError
      puts "Item #{item_id} not found - may be invalid tour ID"
      
    else
      puts "Generic FareHarbor API error: #{error.message}"
    end
    
    ProductionLogger.log_error(error, { item_id: item_id, date_info: date_info })
    
    # Re-raise for proper error handling in calling code
    raise error
  end
end