# Mock booking data for demo purposes
# Includes test customer "Brent" and uses real tour IDs from bookingninja

class MockBookingData
  # Real tour IDs from bookingninja FareHarbor company
  REAL_TOURS = {
    '95427' => 'Snorkel Adventure',
    '95429' => 'AM Fly Fishing Charter',
    '206656' => 'Downtown Asheville Electric Bike Tour',
    '206657' => 'Family Adventure',
    '274080' => 'Islandview Hawaii Shark Dive',
    '277704' => 'Waikiki Beach Cruise'
  }
  
  # Mock HGBB tours for demo (keeping Hawaii theme)
  MOCK_HGBB_TOURS = {
    'hgbb_001' => '🌅 Morning Glass Bottom Boat Tour',
    'hgbb_002' => '🌞 Afternoon Glass Bottom Adventure',
    'hgbb_003' => '🌅 Sunset Glass Bottom Experience',
    'hgbb_004' => '🏝️ Island Hopping Glass Bottom Tour'
  }
  
  def self.get_test_customers
    [
      # VIP Test Customer - Brent
      {
        customer_name: "Brent",
        phone_number: "+13109209114",
        email: "brent@example.com",
        party_size: 2,
        date: Date.today.strftime('%Y-%m-%d'),
        time: "14:00",
        tour_id: "277704", # Real Waikiki Beach Cruise
        tour_name: "Waikiki Beach Cruise",
        booking_reference: "VIP-#{rand(1000..9999)}",
        priority: "vip",
        customer_type: "returning",
        special_requests: "Anniversary trip - please ensure best experience"
      },
      
      # Additional mock customers for demo
      {
        customer_name: "Sarah & Mike Johnson",
        phone_number: "+18085550123",
        email: "sarah.johnson@email.com",
        party_size: 4,
        date: Date.today.strftime('%Y-%m-%d'),
        time: "10:00",
        tour_id: "hgbb_001",
        tour_name: "🌅 Morning Glass Bottom Boat Tour",
        booking_reference: "DEMO-#{rand(1000..9999)}",
        priority: "standard",
        customer_type: "new"
      },
      
      {
        customer_name: "Robert Chen",
        phone_number: "+1415550156",
        email: "rchen@techcorp.com",
        party_size: 1,
        date: Date.today.strftime('%Y-%m-%d'),
        time: "14:00",
        tour_id: "hgbb_002",
        tour_name: "🌞 Afternoon Glass Bottom Adventure",
        booking_reference: "DEMO-#{rand(1000..9999)}",
        priority: "standard",
        customer_type: "standard"
      },
      
      {
        customer_name: "The Martinez Family",
        phone_number: "+15551234567",
        email: "martinez.family@gmail.com",
        party_size: 6,
        date: Date.today.strftime('%Y-%m-%d'),
        time: "16:30",
        tour_id: "hgbb_003",
        tour_name: "🌅 Sunset Glass Bottom Experience",
        booking_reference: "DEMO-#{rand(1000..9999)}",
        priority: "large_party",
        customer_type: "returning",
        special_requests: "Celebrating grandmother's 80th birthday"
      },
      
      {
        customer_name: "Amanda Wilson",
        phone_number: "+12065550189",
        email: "amanda.w@example.com",
        party_size: 3,
        date: Date.today.strftime('%Y-%m-%d'),
        time: "10:00",
        tour_id: "274080", # Real Islandview Hawaii Shark Dive
        tour_name: "Islandview Hawaii Shark Dive",
        booking_reference: "DEMO-#{rand(1000..9999)}",
        priority: "standard",
        customer_type: "adventure_seeker"
      }
    ]
  end
  
  def self.get_affected_bookings_for_date(cancellation_date, cancellation_scope = 'full_day')
    customers = get_test_customers
    
    case cancellation_scope
    when 'single_tour'
      # Return only bookings for a specific tour
      customers.select { |c| c[:tour_id] == 'hgbb_001' } # Just morning tours
      
    when 'full_day'
      # Return all bookings for the date
      customers.select { |c| c[:date] == cancellation_date }
      
    when 'date_range'
      # Return bookings for multiple days (extend for range demo)
      customers.select { |c| Date.parse(c[:date]) >= Date.parse(cancellation_date) }
      
    else
      # Default to full day
      customers.select { |c| c[:date] == cancellation_date }
    end
  end
  
  def self.get_brent_booking
    get_test_customers.find { |c| c[:customer_name] == "Brent" }
  end
  
  def self.get_vip_customers
    get_test_customers.select { |c| c[:priority] == "vip" }
  end
  
  def self.get_large_party_customers
    get_test_customers.select { |c| c[:priority] == "large_party" }
  end
end