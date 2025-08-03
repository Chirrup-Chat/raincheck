require 'json'
require 'time'

class CallLogger
  def initialize
    @log_file = 'logs/voice_calls.json'
    ensure_log_directory
  end
  
  def log_call_initiated(call_id, customer_name, phone_number, tour_date, alternative_dates)
    log_entry = {
      call_id: call_id,
      customer_name: customer_name,
      phone_number: phone_number,
      tour_date: tour_date,
      alternative_dates: alternative_dates,
      status: 'initiated',
      timestamp: Time.now.iso8601,
      outcome: nil
    }
    
    append_to_log(log_entry)
    puts "Call logged: #{call_id} initiated for #{customer_name}"
  end
  
  def log_call_failed(customer_name, phone_number, error_message)
    log_entry = {
      call_id: nil,
      customer_name: customer_name,
      phone_number: phone_number,
      status: 'failed',
      timestamp: Time.now.iso8601,
      error: error_message
    }
    
    append_to_log(log_entry)
    puts "Call failure logged for #{customer_name}: #{error_message}"
  end
  
  def update_call_status(call_id, status, additional_info = {})
    logs = read_logs
    
    logs.each do |log|
      if log['call_id'] == call_id
        log['status'] = status
        log['updated_at'] = Time.now.iso8601
        log['duration'] = additional_info[:duration] if additional_info[:duration]
        log['end_reason'] = additional_info[:end_reason] if additional_info[:end_reason]
        log['transcript'] = additional_info[:transcript] if additional_info[:transcript]
        break
      end
    end
    
    write_logs(logs)
    puts "Call status updated: #{call_id} -> #{status}"
    puts "  Duration: #{additional_info[:duration]}" if additional_info[:duration]
    puts "  End reason: #{additional_info[:end_reason]}" if additional_info[:end_reason]
  end
  
  def get_call_logs
    read_logs
  end
  
  def get_call_stats
    logs = read_logs
    
    {
      total_calls: logs.length,
      successful_calls: logs.count { |log| log['status'] == 'completed' },
      failed_calls: logs.count { |log| log['status'] == 'failed' },
      in_progress_calls: logs.count { |log| log['status'] == 'in-progress' }
    }
  end
  
  private
  
  def ensure_log_directory
    log_dir = File.dirname(@log_file)
    Dir.mkdir(log_dir) unless Dir.exist?(log_dir)
    
    unless File.exist?(@log_file)
      File.write(@log_file, '[]')
    end
  end
  
  def read_logs
    return [] unless File.exist?(@log_file)
    
    begin
      JSON.parse(File.read(@log_file))
    rescue JSON::ParserError
      []
    end
  end
  
  def write_logs(logs)
    File.write(@log_file, JSON.pretty_generate(logs))
  end
  
  def append_to_log(entry)
    logs = read_logs
    logs << entry
    write_logs(logs)
  end
end