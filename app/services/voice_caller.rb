require_relative 'vapi_integration'
require_relative 'call_logger'

class VoiceCaller
  def initialize
    @vapi = VapiIntegration.new
    @logger = CallLogger.new
  end
  
  def make_call(customer_name, phone_number, tour_date, alternative_dates)
    puts "Initiating voice call to #{customer_name} at #{phone_number}"
    
    begin
      # Create the call through Vapi
      call_id = @vapi.create_call(customer_name, phone_number, tour_date, alternative_dates)
      
      # Log the call initiation
      @logger.log_call_initiated(call_id, customer_name, phone_number, tour_date, alternative_dates)
      
      puts "Call initiated successfully. Call ID: #{call_id}"
      call_id
      
    rescue => e
      puts "Failed to initiate call: #{e.message}"
      @logger.log_call_failed(customer_name, phone_number, e.message)
      raise e
    end
  end
  
  def get_call_status(call_id)
    @vapi.get_call_status(call_id)
  end
  
  def make_vip_call(customer_data)
    # Specifically for VIP customers during demo
    customer_name = customer_data[:name]
    phone_number = customer_data[:phone]
    tour_date = customer_data[:original_date]
    alternative_dates = customer_data[:alternatives] || []
    
    puts "=== VIP CALL DEMO ==="
    puts "Calling VIP customer: #{customer_name}"
    puts "Original tour date: #{tour_date}"
    puts "Alternative dates: #{alternative_dates.join(', ')}"
    puts "===================="
    
    make_call(customer_name, phone_number, tour_date, alternative_dates)
  end
  
  def check_and_update_call_status(call_id)
    begin
      status = get_call_status(call_id)
      @logger.update_call_status(call_id, status)
      status
    rescue => e
      puts "Failed to check call status for #{call_id}: #{e.message}"
      'error'
    end
  end
end