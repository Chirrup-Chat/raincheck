# Circuit Breaker Service for FareHarbor API Integration
# Implements intelligent circuit breaker patterns to handle API failures gracefully
# Provides exponential backoff, failure tracking, and automatic recovery

require_relative 'production_logger'

class CircuitBreakerService
  class CircuitOpenError < StandardError; end
  
  # Circuit breaker states
  CLOSED = :closed      # Normal operation
  OPEN = :open         # Circuit is open, failing fast
  HALF_OPEN = :half_open # Testing if service has recovered
  
  # Configuration
  FAILURE_THRESHOLD = 5    # Number of failures before opening circuit
  SUCCESS_THRESHOLD = 3    # Number of successes needed to close circuit
  TIMEOUT_DURATION = 60    # Seconds before attempting half-open
  EXPONENTIAL_BASE = 2     # Base for exponential backoff
  MAX_BACKOFF = 300        # Maximum backoff time in seconds
  
  def initialize(service_name, redis: nil)
    @service_name = service_name
    @redis = redis
    @state = CLOSED
    @failure_count = 0
    @success_count = 0
    @last_failure_time = nil
    @next_attempt_time = Time.now
  end
  
  # Execute a block with circuit breaker protection
  def call(&block)
    raise CircuitOpenError, "Circuit breaker is OPEN for #{@service_name}" if circuit_open?
    
    begin
      result = execute_with_monitoring(&block)
      on_success
      result
    rescue => e
      on_failure(e)
      raise e
    end
  end
  
  # Check if circuit should allow request
  def can_execute?
    case @state
    when CLOSED
      true
    when OPEN
      if Time.now >= @next_attempt_time
        transition_to_half_open
        true
      else
        false
      end
    when HALF_OPEN
      true
    end
  end
  
  # Get current circuit breaker status
  def status
    {
      service: @service_name,
      state: @state,
      failure_count: @failure_count,
      success_count: @success_count,
      last_failure_time: @last_failure_time,
      next_attempt_time: @next_attempt_time,
      backoff_seconds: calculate_backoff_time
    }
  end
  
  # Reset circuit breaker to closed state
  def reset!
    @state = CLOSED
    @failure_count = 0
    @success_count = 0
    @last_failure_time = nil
    @next_attempt_time = Time.now
    
    ProductionLogger.logger.info({
      event: 'circuit_breaker_reset',
      service: @service_name,
      timestamp: Time.now.iso8601
    }.to_json)
  end
  
  # Health check for circuit breaker
  def health_check
    {
      service: @service_name,
      status: circuit_healthy? ? 'healthy' : 'unhealthy',
      state: @state,
      failure_rate: calculate_failure_rate,
      uptime_percentage: calculate_uptime_percentage
    }
  end
  
  private
  
  def execute_with_monitoring(&block)
    start_time = Time.now
    result = block.call
    duration = (Time.now - start_time) * 1000
    
    ProductionLogger.log_performance_metric("#{@service_name}_circuit_breaker_success", duration, {
      state: @state,
      failure_count: @failure_count
    })
    
    result
  end
  
  def on_success
    @success_count += 1
    
    case @state
    when HALF_OPEN
      if @success_count >= SUCCESS_THRESHOLD
        transition_to_closed
      end
    when CLOSED
      # Reset failure count on successful calls
      @failure_count = 0 if @failure_count > 0
    end
    
    log_circuit_event('success')
  end
  
  def on_failure(error)
    @failure_count += 1
    @last_failure_time = Time.now
    @success_count = 0
    
    case @state
    when CLOSED
      if @failure_count >= FAILURE_THRESHOLD
        transition_to_open
      end
    when HALF_OPEN
      transition_to_open
    end
    
    log_circuit_event('failure', error)
  end
  
  def circuit_open?
    @state == OPEN && Time.now < @next_attempt_time
  end
  
  def circuit_healthy?
    @state == CLOSED || (@state == HALF_OPEN && @success_count > 0)
  end
  
  def transition_to_open
    @state = OPEN
    backoff_time = calculate_backoff_time
    @next_attempt_time = Time.now + backoff_time
    
    ProductionLogger.logger.warn({
      event: 'circuit_breaker_opened',
      service: @service_name,
      failure_count: @failure_count,
      backoff_seconds: backoff_time,
      next_attempt_time: @next_attempt_time.iso8601
    }.to_json)
  end
  
  def transition_to_half_open
    @state = HALF_OPEN
    @success_count = 0
    
    ProductionLogger.logger.info({
      event: 'circuit_breaker_half_open',
      service: @service_name,
      attempting_recovery: true
    }.to_json)
  end
  
  def transition_to_closed
    @state = CLOSED
    @failure_count = 0
    @success_count = 0
    
    ProductionLogger.logger.info({
      event: 'circuit_breaker_closed',
      service: @service_name,
      recovered: true
    }.to_json)
  end
  
  def calculate_backoff_time
    # Exponential backoff with jitter
    base_backoff = [TIMEOUT_DURATION * (EXPONENTIAL_BASE ** [@failure_count - FAILURE_THRESHOLD, 5].min), MAX_BACKOFF].min
    jitter = rand(0.1..0.3) * base_backoff
    (base_backoff + jitter).to_i
  end
  
  def calculate_failure_rate
    total_attempts = @failure_count + @success_count
    return 0.0 if total_attempts == 0
    (@failure_count.to_f / total_attempts * 100).round(2)
  end
  
  def calculate_uptime_percentage
    # Simplified uptime calculation based on circuit state
    case @state
    when CLOSED then 100.0
    when HALF_OPEN then 50.0
    when OPEN then 0.0
    end
  end
  
  def log_circuit_event(event_type, error = nil)
    log_data = {
      event: "circuit_breaker_#{event_type}",
      service: @service_name,
      state: @state,
      failure_count: @failure_count,
      success_count: @success_count,
      timestamp: Time.now.iso8601
    }
    
    if error
      log_data[:error_class] = error.class.name
      log_data[:error_message] = error.message
      ProductionLogger.logger.warn(log_data.to_json)
    else
      ProductionLogger.logger.info(log_data.to_json)
    end
  end
end

# FareHarbor-specific circuit breaker wrapper
class FareHarborCircuitBreaker
  def initialize
    @circuit_breaker = CircuitBreakerService.new('fareharbor_api')
  end
  
  # Execute FareHarbor API call with circuit breaker protection
  def execute(&block)
    @circuit_breaker.call(&block)
  rescue CircuitBreakerService::CircuitOpenError => e
    ProductionLogger.logger.warn({
      event: 'fareharbor_circuit_open',
      message: 'FareHarbor API circuit breaker is open, using fallback',
      next_attempt: @circuit_breaker.status[:next_attempt_time]
    }.to_json)
    
    # Return nil to trigger fallback behavior
    nil
  end
  
  # Health check for FareHarbor circuit breaker
  def health_check
    @circuit_breaker.health_check
  end
  
  # Get detailed status
  def status
    @circuit_breaker.status
  end
  
  # Reset circuit breaker (for admin use)
  def reset!
    @circuit_breaker.reset!
  end
end

puts "⚡ CircuitBreakerService loaded - Advanced error recovery for FareHarbor API"