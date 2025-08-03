# Raincheck - AI-Powered Tour Cancellation Management

An intelligent system that automatically handles tour cancellations and customer rebooking using weather monitoring, voice AI, and smart scheduling.

## Overview

Raincheck helps tour operators manage weather-related cancellations by:
- 🌦️ **Monitoring weather conditions** in real-time
- 🤖 **Making intelligent cancellation decisions** based on safety thresholds
- 📞 **Calling VIP customers** with voice AI for personalized service
- 📅 **Finding alternative bookings** automatically
- 📊 **Providing real-time dashboard** for operations management

## Features

### Core Functionality
- **Weather Monitoring**: Real-time weather data integration with safety thresholds
- **Automatic Cancellation**: Smart decision-making for tour safety
- **Voice AI Integration**: Automated phone calls to VIP customers
- **Rebooking System**: Integration with booking platforms for alternatives
- **Real-time Dashboard**: Live operations monitoring and control

### Integration Points
- **Weather Data**: Ambee API via Composio platform
- **Voice AI**: Vapi platform for natural conversations
- **SMS Notifications**: Twilio for customer communications
- **Booking Platform**: FareHarbor API integration
- **AI Processing**: Claude API for intelligent decision-making

## Quick Start

### Prerequisites
- Ruby 2.7+ with bundler
- API keys for integrated services (see Configuration)

### Installation
```bash
git clone <repository-url>
cd raincheck-app
bundle install
```

### Configuration
Copy the environment template and configure your API keys:
```bash
cp .env.example .env
# Edit .env with your API credentials
```

### Running the Application
```bash
# Development mode with auto-reload
./start.sh

# Production mode
ruby app.rb
```

The application will be available at `http://localhost:4567`

## Configuration

### Required Environment Variables

**Weather Monitoring:**
```bash
AMBEE_API_KEY=your_ambee_api_key
```

**Voice AI:**
```bash
VAPI_API_KEY=your_vapi_api_key
VAPI_PHONE_NUMBER=your_vapi_phone_number_id
```

**SMS Notifications:**
```bash
TWILIO_ACCOUNT_SID=your_twilio_sid
TWILIO_AUTH_TOKEN=your_twilio_token
TWILIO_PHONE_NUMBER=your_twilio_number
```

**Booking Integration:**
```bash
FAREHARBOR_APP_KEY=your_app_key
FAREHARBOR_USER_API_KEY=your_user_key
FAREHARBOR_SHORTNAME=your_company_shortname
```

### Weather Safety Thresholds

Default cancellation triggers:
- Wind speed > 25 mph
- Wave height > 6 feet
- Visibility < 1 mile
- Active severe weather warnings

## API Endpoints

### Dashboard
- `GET /` - Main dashboard interface
- `GET /cancellation/calendar/status` - Calendar data for UI

### Weather Monitoring
- `POST /weather/trigger` - Check weather and trigger cancellations
- `GET /weather/status` - Current weather conditions

### Cancellation Management
- `POST /cancellation/manual` - Manually trigger cancellation workflow

### Voice Communications
- `POST /voice/call` - Initiate voice call to customer
- `GET /voice/status/:call_id` - Check call status
- `GET /voice/logs` - Retrieve call history

### Booking Integration
- `GET /fareharbor/availability` - Check available tours
- `GET /fareharbor/status` - Integration health status

### Voice AI Tools
- `POST /vapi/check-availability` - Availability lookup for voice AI
- `POST /vapi/weather-check` - Weather information for voice AI

## Architecture

### Service Components
- **WeatherMonitor**: Real-time weather data processing
- **CancellationDecider**: Intelligent cancellation decision logic
- **VoiceCaller**: Voice AI integration for customer calls
- **AvailabilityFinder**: Rebooking option discovery
- **FareHarborClient**: Booking platform integration with circuit breaker

### Data Flow
```
Weather Data → Cancellation Decision → Customer Notification → Rebooking
                     ↓
             Dashboard Updates ← Voice AI ← VIP Customers
```

## Safety Features

### Circuit Breaker Pattern
- Automatic failover for API integrations
- Graceful degradation with mock data fallbacks
- Health monitoring and status reporting

### Error Handling
- Comprehensive logging for all operations
- Fallback mechanisms for critical functions
- Real-time error reporting via dashboard

## Development

### Project Structure
```
raincheck-app/
├── app.rb                 # Main Sinatra application
├── app/services/          # Business logic services
├── public/               # Frontend dashboard assets
├── config/               # Service configuration files
├── lib/                  # Shared utilities
└── start.sh              # Development startup script
```

### Adding New Integrations
1. Create service class in `app/services/`
2. Add configuration to `config/`
3. Implement API endpoints in `app.rb`
4. Update dashboard integration in `public/`

## Production Deployment

### Environment Setup
- Ensure all required environment variables are configured
- Set up monitoring for service health
- Configure backup systems for critical operations

### Monitoring
- Dashboard provides real-time system status
- API health checks available for all integrations
- Comprehensive logging for audit and debugging

## License

This project is licensed under the MIT License.

## Support

For issues and questions:
- Check the troubleshooting section in documentation
- Review API integration status via dashboard
- Verify environment configuration

---

**Raincheck**: Transforming weather disruptions into seamless customer experiences.