#!/bin/bash

echo "🌊 Starting Raincheck Demo - Hawaii Glass Bottom Boats"
echo "=================================================="

# Check if .env file exists
if [ ! -f ".env" ]; then
    echo "❌ Error: .env file not found. Please copy .env.example to .env and configure your API keys."
    exit 1
fi

# Install dependencies if needed
echo "📦 Installing dependencies..."
bundle install --quiet

# Start the Sinatra application
echo "🚀 Starting Raincheck application..."
echo "📊 Dashboard will be available at: http://localhost:4567"
echo "🎯 API endpoints ready:"
echo "   • POST /cancellation/manual - Manual cancellation workflow"
echo "   • POST /weather/trigger - Weather-based cancellation"
echo "   • POST /voice/call - Initiate customer calls"
echo "   • GET / - Main dashboard"
echo ""
echo "⏰ Application ready! Press Ctrl+C to stop"
echo "=================================================="

# Start the application with auto-reload for development
bundle exec rerun 'ruby app.rb'