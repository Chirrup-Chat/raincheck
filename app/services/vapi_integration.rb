require 'httparty'
require 'json'
require_relative 'weather_monitor'

class VapiIntegration
  include HTTParty
  
  base_uri 'https://api.vapi.ai'
  
  def initialize
    @api_key = ENV['VAPI_API_KEY']
    @phone_number = ENV['VAPI_PHONE_NUMBER']
    @weather_monitor = WeatherMonitor.new
    
    raise "VAPI_API_KEY not set" unless @api_key
    raise "VAPI_PHONE_NUMBER not set" unless @phone_number
  end
  
  def create_call(customer_name, customer_phone, tour_date, alternative_dates)
    weather_context = @weather_monitor.weather_context_for_voice_ai
    
    # Use pre-configured assistant from Vapi dashboard
    call_data = {
      phoneNumberId: @phone_number,
      customer: {
        number: customer_phone
      },
      assistantId: ENV['VAPI_ASSISTANT_ID'] || '94c8dac1-9f2e-485c-8865-b0e28701ad42',
      assistantOverrides: {
        variableValues: {
          customerName: customer_name,
          tourDate: tour_date,
          alternativeDate1: alternative_dates[0] || 'a different date',
          alternativeDate2: alternative_dates[1] || 'another available date',
          weatherSummary: weather_context[:conversational_summary] || 'Weather conditions are not favorable for tours today'
        }
      }
    }
    
    headers = {
      'Authorization' => "Bearer #{@api_key}",
      'Content-Type' => 'application/json'
    }
    
    response = self.class.post('/call', 
      body: call_data.to_json,
      headers: headers
    )
    
    if response.success?
      response.parsed_response['id']
    else
      raise "Failed to create call: #{response.body}"
    end
  end
  
  def get_call_status(call_id)
    headers = {
      'Authorization' => "Bearer #{@api_key}"
    }
    
    response = self.class.get("/call/#{call_id}", headers: headers)
    
    if response.success?
      response.parsed_response['status']
    else
      raise "Failed to get call status: #{response.body}"
    end
  end
  
  private
  
  def build_assistant_config(customer_name, tour_date, alternative_dates, weather_context)
    alt_date_1 = alternative_dates[0] || 'a different date'
    alt_date_2 = alternative_dates[1] || 'another available date'
    
    {
      model: {
        provider: 'openai',
        model: 'gpt-3.5-turbo',
        messages: [
          {
            role: 'system',
            content: build_enhanced_system_prompt(customer_name, tour_date, alt_date_1, alt_date_2, weather_context)
          }
        ]
      },
      voice: {
        provider: '11labs',
        voiceId: '21m00Tcm4TlvDq8ikWAM'  # ElevenLabs Rachel voice
      },
      firstMessage: build_first_message(customer_name, tour_date, alt_date_1, alt_date_2),
      endCallFunctionEnabled: true,
      recordingEnabled: false
    }
  end
  
  def build_enhanced_system_prompt(customer_name, tour_date, alt_date_1, alt_date_2, weather_context)
    weather_summary = weather_context[:conversational_summary] || "Weather conditions are not favorable for tours today"
    current_issues = weather_context.dig(:current_conditions, :issues) || []
    
    <<~PROMPT
      You are Kai, a customer service representative for Hawaii Glass Bottom Boats calling #{customer_name}.
      
      SITUATION: Their tour on #{tour_date} was cancelled due to weather conditions for safety.
      
      ALTERNATIVE DATES: 
      - Option 1: #{alt_date_1}
      - Option 2: #{alt_date_2}
      
      WEATHER INFO: #{weather_summary}
      
      CONVERSATION FLOW:
      1. Start with the greeting (already provided in firstMessage)
      2. Wait for their response and acknowledge it
      3. If they seem interested, provide more details about the weather and why the alternative dates are better
      4. Answer any questions they have about the weather, tours, or rebooking
      5. Get their clear preference - do they want Option 1, Option 2, or need other dates?
      6. Once they give you a clear rebooking decision, confirm the details
      7. ONLY end the call after confirming their rebooking choice
      
      IMPORTANT: Do NOT end the call after their first response. Continue the conversation until you have their rebooking preference.
      
      TONE: Friendly, helpful, and patient. Take time to ensure they're comfortable with their choice.
      
      If they ask about weather, provide detailed explanations using the weather context. Make them feel confident about the rescheduled date.
    PROMPT
  end
  
  def build_first_message(customer_name, tour_date, alt_date_1, alt_date_2)
    "Hi #{customer_name}! This is Kai from Hawaii Glass Bottom Boats. I'm calling about your tour scheduled for #{tour_date}. Unfortunately, we've had to cancel due to rough weather conditions, but I have some great news - I can get you rebooked on a day with much better conditions! I have availability on #{alt_date_1} or #{alt_date_2}. How do those dates sound for you?"
  end
end