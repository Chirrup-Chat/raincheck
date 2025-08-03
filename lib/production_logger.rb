# Production Logging and Monitoring for Raincheck
# Comprehensive logging system for production diagnostics and monitoring

require 'logger'
require 'json'
require 'time'

class ProductionLogger
  class << self
    def setup_logger
      @logger = Logger.new(STDOUT)
      @logger.level = production? ? Logger::INFO : Logger::DEBUG
      @logger.formatter = proc do |severity, datetime, progname, msg|
        {
          timestamp: datetime.iso8601,
          level: severity,
          app: 'raincheck',
          environment: environment,
          message: msg,
          pid: Process.pid
        }.to_json + "\n"
      end
      @logger
    end

    def logger
      @logger ||= setup_logger
    end

    def log_rebooking_attempt(customer_data, original_booking, rebooking_result)
      logger.info({
        event: 'rebooking_attempt',
        customer_name: customer_data[:customer_name],
        phone_number: mask_phone(customer_data[:phone_number]),
        original_date: original_booking[:date],
        new_date: rebooking_result[:new_date],
        tour_name: original_booking[:tour_name],
        party_size: customer_data[:party_size],
        success: rebooking_result[:success],
        rebooking_id: rebooking_result[:id],
        errors: rebooking_result[:errors]
      }.to_json)
    end

    def log_weather_cancellation(date, weather_data, affected_bookings_count)
      logger.info({
        event: 'weather_cancellation',
        cancelled_date: date,
        weather_conditions: weather_data,
        affected_bookings: affected_bookings_count,
        timestamp: Time.now.iso8601
      }.to_json)
    end

    def log_availability_check(item_id, date, availability_result)
      logger.info({
        event: 'availability_check',
        item_id: item_id,
        date: date,
        available_capacity: availability_result&.dig('available_capacity'),
        time_slots: availability_result&.dig('time_slots'),
        earliest_time: availability_result&.dig('earliest_time'),
        api_success: !availability_result.nil?
      }.to_json)
    end

    def log_fareharbor_api_call(endpoint, success, response_data = nil, error = nil)
      # Handle both hash and array response data
      rate_limit_status = nil
      if response_data.is_a?(Hash)
        rate_limit_status = response_data.dig('rate_limit')
      end
      
      logger.info({
        event: 'fareharbor_api_call',
        endpoint: endpoint,
        success: success,
        response_size: response_data&.size,
        error: error&.message,
        rate_limit_status: rate_limit_status
      }.to_json)
    end

    def log_sms_notification(customer_data, message_type, result)
      logger.info({
        event: 'sms_notification',
        customer_name: customer_data[:customer_name],
        phone_number: mask_phone(customer_data[:phone_number]),
        message_type: message_type,
        success: result[:success],
        twilio_sid: result[:twilio_sid],
        error: result[:error]
      }.to_json)
    end

    def log_voice_call_attempt(customer_data, call_result)
      logger.info({
        event: 'voice_call_attempt',
        customer_name: customer_data[:customer_name],
        phone_number: mask_phone(customer_data[:phone_number]),
        call_priority: customer_data[:priority],
        success: call_result[:success],
        call_sid: call_result[:call_sid],
        duration: call_result[:duration],
        error: call_result[:error]
      }.to_json)
    end

    def log_performance_metric(metric_name, duration_ms, details = {})
      logger.info({
        event: 'performance_metric',
        metric: metric_name,
        duration_ms: duration_ms.round(2),
        details: details
      }.to_json)
    end

    def log_error(error, context = {})
      logger.error({
        event: 'application_error',
        error_class: error.class.name,
        error_message: error.message,
        backtrace: error.backtrace&.first(10),
        context: context
      }.to_json)
    end

    def log_system_health_check(checks)
      logger.info({
        event: 'system_health_check',
        weather_api_healthy: checks[:weather_api],
        fareharbor_healthy: checks[:fareharbor],
        twilio_healthy: checks[:twilio],
        vapi_healthy: checks[:vapi],
        timestamp: Time.now.iso8601
      }.to_json)
    end

    def log_agent_action(agent_name, action, result, duration_ms = nil)
      log_data = {
        event: 'agent_action',
        agent: agent_name,
        action: action,
        success: result[:success],
        timestamp: Time.now.iso8601
      }
      
      log_data[:duration_ms] = duration_ms.round(2) if duration_ms
      log_data[:details] = result[:details] if result[:details]
      log_data[:error] = result[:error] if result[:error]
      
      logger.info(log_data.to_json)
    end

    private

    def mask_phone(phone_number)
      return nil if phone_number.nil?
      # Mask middle digits: +1555***4567
      phone_number.gsub(/(\+\d{4})\d{3}(\d{4})/, '\1***\2')
    end

    def production?
      ENV['RACK_ENV'] == 'production' || ENV['RAILS_ENV'] == 'production'
    end

    def environment
      ENV['RACK_ENV'] || ENV['RAILS_ENV'] || 'development'
    end
  end
end

# Performance monitoring decorator
module PerformanceMonitoring
  def self.included(base)
    base.extend(ClassMethods)
  end

  module ClassMethods
    def monitor_performance(method_name)
      alias_method "#{method_name}_without_monitoring", method_name
      
      define_method method_name do |*args, **kwargs|
        start_time = Time.now
        result = send("#{method_name}_without_monitoring", *args, **kwargs)
        duration = (Time.now - start_time) * 1000
        
        ProductionLogger.log_performance_metric(
          "#{self.class.name}##{method_name}",
          duration,
          { args_count: args.size, kwargs_count: kwargs.size }
        )
        
        result
      end
    end
  end
end