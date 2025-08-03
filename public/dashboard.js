// Dashboard Real-time Updates
class RaincheckDashboard {
    constructor() {
        this.lastUpdate = new Date();
        this.pollingInterval = 2000; // 2 seconds
        this.bookingIndex = 0;
        this.actionIndex = 0;
        this.metrics = {
            processed: 0,
            timeSaved: 0,
            revenue: 0,
            voiceCalls: 0
        };
        
        this.mockBookings = [
            {id: 1, customer: "Johnson Family", phone: "(808) 555-0123", originalDate: "Aug 3, 10:00 AM", status: "pending", priority: "standard"},
            {id: 2, customer: "Sarah Chen", phone: "(808) 555-0124", originalDate: "Aug 3, 10:30 AM", status: "rebooked", priority: "vip"},
            {id: 3, customer: "Brent", phone: "+13109209114", originalDate: "Aug 3, 10:45 AM", status: "pending", priority: "vip"},
            {id: 4, customer: "Mike Rodriguez", phone: "(808) 555-0125", originalDate: "Aug 3, 11:00 AM", status: "pending", priority: "standard"},
            {id: 5, customer: "Emily Wong", phone: "(808) 555-0126", originalDate: "Aug 3, 11:30 AM", status: "cancelled", priority: "standard"},
            {id: 6, customer: "David Kim", phone: "(808) 555-0127", originalDate: "Aug 3, 12:00 PM", status: "rebooked", priority: "vip"},
            {id: 7, customer: "Lisa Thompson", phone: "(808) 555-0128", originalDate: "Aug 3, 12:30 PM", status: "pending", priority: "standard"},
            {id: 8, customer: "Robert Garcia", phone: "(808) 555-0129", originalDate: "Aug 3, 1:00 PM", status: "rebooked", priority: "standard"},
            {id: 9, customer: "Amanda Scott", phone: "(808) 555-0130", originalDate: "Aug 3, 1:30 PM", status: "pending", priority: "vip"},
            {id: 10, customer: "Carlos Martinez", phone: "(808) 555-0131", originalDate: "Aug 3, 2:00 PM", status: "rebooked", priority: "standard"}
        ];

        this.mockActions = [
            {time: "2:32 PM", action: "System monitoring weather conditions for Waikiki", type: "data"},
            {time: "2:33 PM", action: "Weather conditions remain within safe thresholds", type: "processing"},
            {time: "2:34 PM", action: "Dashboard ready - awaiting manual cancellation triggers", type: "alert"},
            {time: "2:35 PM", action: "VIP customer Brent added to priority monitoring list", type: "voice"},
            {time: "2:36 PM", action: "FareHarbor integration active - 4 tour options available", type: "data"}
        ];

        this.voiceCalls = [
            {id: "call_001", customer: "Brent", status: "queued", duration: "--", outcome: "Ready for live demo call"},
            {id: "call_002", customer: "Sarah Chen", status: "completed", duration: "1:45", outcome: "Rebooked to Aug 4, 2:00 PM"},
            {id: "call_003", customer: "David Kim", status: "completed", duration: "2:30", outcome: "Rebooked to Aug 5, 10:00 AM"}
        ];

        this.init();
    }

    init() {
        this.updateLastUpdated();
        this.loadInitialData();
        this.startPolling();
    }

    updateLastUpdated() {
        const now = new Date();
        const timeString = now.toLocaleTimeString('en-US', {
            hour: '2-digit',
            minute: '2-digit',
            second: '2-digit'
        });
        document.getElementById('last-updated').textContent = timeString;
        this.lastUpdate = now;
    }

    loadInitialData() {
        // Load initial bookings
        this.updateBookingsTable();
        
        // Load initial actions
        this.updateActionsLog();
        
        // Load voice call status
        this.updateVoiceStatus();
        
        // Update metrics
        this.updateMetrics();
    }

    updateBookingsTable() {
        const tbody = document.getElementById('bookings-table');
        const visibleBookings = this.mockBookings.slice(0, Math.min(this.bookingIndex + 1, 10));
        
        tbody.innerHTML = visibleBookings.map(booking => {
            const statusBadge = this.getStatusBadge(booking.status);
            const priorityIcon = booking.priority === 'vip' ? '<i data-feather="star" class="w-4 h-4 text-yellow-500 inline mr-1"></i>' : '';
            
            return `
                <tr class="fade-in">
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                        ${priorityIcon}${booking.customer}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">${booking.originalDate}</td>
                    <td class="px-6 py-4 whitespace-nowrap">${statusBadge}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        ${this.getActionButton(booking)}
                    </td>
                </tr>
            `;
        }).join('');
        
        // Re-initialize feather icons
        feather.replace();
    }

    getStatusBadge(status) {
        const badges = {
            'pending': '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800">Pending</span>',
            'rebooked': '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">Rebooked</span>',
            'cancelled': '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800">Cancelled</span>'
        };
        return badges[status] || badges['pending'];
    }

    getActionButton(booking) {
        switch(booking.status) {
            case 'pending':
                return '<button class="text-blue-600 hover:text-blue-900 text-xs">Send Reminder</button>';
            case 'rebooked':
                return '<span class="text-green-600 text-xs">Confirmed</span>';
            case 'cancelled':
                return '<span class="text-red-600 text-xs">Refund Processed</span>';
            default:
                return '';
        }
    }

    updateActionsLog() {
        const feed = document.getElementById('actions-feed');
        const visibleActions = this.mockActions.slice(0, Math.min(this.actionIndex + 1, this.mockActions.length));
        
        feed.innerHTML = visibleActions.map((action, index) => {
            const icon = this.getActionIcon(action.type);
            const isLast = index === visibleActions.length - 1;
            
            return `
                <li class="fade-in">
                    <div class="relative pb-8 ${isLast ? '' : ''}">
                        ${!isLast ? '<span class="absolute top-4 left-4 -ml-px h-full w-0.5 bg-gray-200"></span>' : ''}
                        <div class="relative flex space-x-3">
                            <div class="flex h-8 w-8 items-center justify-center rounded-full ${this.getActionColor(action.type)} ring-8 ring-white">
                                ${icon}
                            </div>
                            <div class="min-w-0 flex-1 pt-1.5 flex justify-between space-x-4">
                                <div>
                                    <p class="text-sm text-gray-900">${action.action}</p>
                                </div>
                                <div class="text-right text-sm whitespace-nowrap text-gray-500">
                                    ${action.time}
                                </div>
                            </div>
                        </div>
                    </div>
                </li>
            `;
        }).join('');
        
        feather.replace();
    }

    getActionIcon(type) {
        const icons = {
            'alert': '<i data-feather="alert-triangle" class="w-4 h-4 text-white"></i>',
            'decision': '<i data-feather="zap" class="w-4 h-4 text-white"></i>',
            'data': '<i data-feather="database" class="w-4 h-4 text-white"></i>',
            'processing': '<i data-feather="cpu" class="w-4 h-4 text-white"></i>',
            'communication': '<i data-feather="message-circle" class="w-4 h-4 text-white"></i>',
            'voice': '<i data-feather="phone" class="w-4 h-4 text-white"></i>',
            'success': '<i data-feather="check" class="w-4 h-4 text-white"></i>',
            'refund': '<i data-feather="dollar-sign" class="w-4 h-4 text-white"></i>'
        };
        return icons[type] || icons['processing'];
    }

    getActionColor(type) {
        const colors = {
            'alert': 'bg-orange-500',
            'decision': 'bg-orange-600', 
            'data': 'bg-blue-500',
            'processing': 'bg-gray-500',
            'communication': 'bg-orange-400',
            'voice': 'bg-orange-500',
            'success': 'bg-green-600',
            'refund': 'bg-orange-300'
        };
        return colors[type] || colors['processing'];
    }

    updateVoiceStatus() {
        const container = document.getElementById('voice-status');
        
        container.innerHTML = this.voiceCalls.map(call => {
            const statusColor = {
                'completed': 'bg-green-100 text-green-800',
                'in-progress': 'bg-orange-100 text-orange-800',
                'queued': 'bg-yellow-100 text-yellow-800'
            }[call.status];
            
            const statusIcon = {
                'completed': 'check-circle',
                'in-progress': 'phone-call',
                'queued': 'clock'
            }[call.status];
            
            return `
                <div class="flex items-center justify-between p-3 bg-gray-50 rounded-lg fade-in">
                    <div class="flex items-center space-x-3">
                        <i data-feather="${statusIcon}" class="w-4 h-4 text-gray-600"></i>
                        <div>
                            <p class="text-sm font-medium text-gray-900">${call.customer}</p>
                            <p class="text-xs text-gray-500">${call.outcome}</p>
                        </div>
                    </div>
                    <div class="text-right">
                        <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium ${statusColor}">
                            ${call.status}
                        </span>
                        <p class="text-xs text-gray-500 mt-1">${call.duration}</p>
                    </div>
                </div>
            `;
        }).join('');
        
        feather.replace();
    }

    updateMetrics() {
        // Simulate progressive updates
        const processed = Math.min(this.bookingIndex + 35, 50);
        const timeSaved = (processed * 0.03).toFixed(1);
        const revenue = processed * 165;
        const voiceCalls = Math.min(Math.floor(this.actionIndex / 5), 3);
        
        document.getElementById('bookings-processed').textContent = processed;
        document.getElementById('time-saved').textContent = timeSaved;
        document.getElementById('revenue-retained').textContent = revenue.toLocaleString();
        document.getElementById('voice-calls').textContent = voiceCalls;
        
        this.metrics = { processed, timeSaved, revenue, voiceCalls };
    }

    simulateProgress() {
        // Add new booking every few updates
        if (this.bookingIndex < this.mockBookings.length - 1 && Math.random() > 0.7) {
            this.bookingIndex++;
            this.updateBookingsTable();
        }
        
        // Add new action every update
        if (this.actionIndex < this.mockActions.length - 1) {
            this.actionIndex++;
            this.updateActionsLog();
        }
        
        // Randomly update booking statuses
        if (Math.random() > 0.8) {
            const pendingBookings = this.mockBookings.filter(b => b.status === 'pending');
            if (pendingBookings.length > 0) {
                const randomBooking = pendingBookings[Math.floor(Math.random() * pendingBookings.length)];
                randomBooking.status = Math.random() > 0.8 ? 'cancelled' : 'rebooked';
                this.updateBookingsTable();
            }
        }
        
        // Update voice call statuses
        if (Math.random() > 0.7) {
            this.voiceCalls.forEach(call => {
                if (call.status === 'in-progress' && Math.random() > 0.5) {
                    call.status = 'completed';
                    call.duration = `${Math.floor(Math.random() * 3) + 2}:${Math.floor(Math.random() * 60).toString().padStart(2, '0')}`;
                    call.outcome = `Rebooked to Aug ${Math.floor(Math.random() * 7) + 4}, ${Math.floor(Math.random() * 8) + 9}:00 AM`;
                }
            });
            this.updateVoiceStatus();
        }
        
        this.updateMetrics();
    }

    startPolling() {
        setInterval(() => {
            this.updateLastUpdated();
            this.simulateProgress();
        }, this.pollingInterval);
    }

    initializeModalHandlers() {
        const modal = document.getElementById('cancellation-modal');
        const triggerBtn = document.getElementById('trigger-cancellation-btn');
        const closeBtn = document.getElementById('close-modal');
        const cancelBtn = document.getElementById('cancel-modal');
        const confirmBtn = document.getElementById('confirm-cancellation');
        
        // Modal state
        let selectedType = null;
        let selectedDates = [];
        let selectedTime = null;
        let selectedReason = null;

        // Open modal
        triggerBtn.addEventListener('click', () => {
            modal.classList.remove('hidden');
            feather.replace();
        });

        // Close modal
        const closeModal = () => {
            modal.classList.add('hidden');
            resetModalState();
        };
        
        closeBtn.addEventListener('click', closeModal);
        cancelBtn.addEventListener('click', closeModal);
        
        // Close on backdrop click
        modal.addEventListener('click', (e) => {
            if (e.target === modal) closeModal();
        });

        // Reset modal state
        const resetModalState = () => {
            selectedType = null;
            selectedDates = [];
            selectedTime = null;
            selectedReason = null;
            
            // Reset UI
            document.querySelectorAll('.cancellation-option').forEach(opt => {
                opt.classList.remove('border-orange-500', 'bg-orange-50');
                opt.classList.add('border-gray-200');
            });
            
            document.querySelectorAll('.calendar-day').forEach(day => {
                day.classList.remove('bg-orange-500', 'text-white');
            });
            
            document.querySelectorAll('.tour-time').forEach(time => {
                time.classList.remove('border-orange-500', 'bg-orange-50');
                time.classList.add('border-gray-200');
            });
            
            document.getElementById('tour-time-section').classList.add('hidden');
            document.getElementById('cancellation-summary').classList.add('hidden');
            document.getElementById('cancellation-reason').value = '';
            confirmBtn.disabled = true;
        };

        // Cancellation type selection
        document.querySelectorAll('.cancellation-option').forEach(option => {
            option.addEventListener('click', () => {
                // Reset previous selection
                document.querySelectorAll('.cancellation-option').forEach(opt => {
                    opt.classList.remove('border-orange-500', 'bg-orange-50');
                    opt.classList.add('border-gray-200');
                });
                
                // Select current option
                option.classList.remove('border-gray-200');
                option.classList.add('border-orange-500', 'bg-orange-50');
                selectedType = option.dataset.type;
                
                // Show/hide tour time section
                const tourTimeSection = document.getElementById('tour-time-section');
                if (selectedType === 'single') {
                    tourTimeSection.classList.remove('hidden');
                } else {
                    tourTimeSection.classList.add('hidden');
                    selectedTime = null;
                }
                
                updateSummary();
            });
        });

        // Calendar day selection
        document.querySelectorAll('.calendar-day').forEach(day => {
            day.addEventListener('click', () => {
                const date = day.dataset.date;
                
                if (selectedType === 'range') {
                    // Range selection logic
                    if (selectedDates.includes(date)) {
                        selectedDates = selectedDates.filter(d => d !== date);
                        day.classList.remove('bg-orange-500', 'text-white');
                    } else {
                        selectedDates.push(date);
                        day.classList.add('bg-orange-500', 'text-white');
                    }
                } else {
                    // Single date selection
                    document.querySelectorAll('.calendar-day').forEach(d => {
                        d.classList.remove('bg-orange-500', 'text-white');
                    });
                    selectedDates = [date];
                    day.classList.add('bg-orange-500', 'text-white');
                }
                
                updateSummary();
            });
        });

        // Tour time selection
        document.querySelectorAll('.tour-time').forEach(timeSlot => {
            timeSlot.addEventListener('click', () => {
                document.querySelectorAll('.tour-time').forEach(slot => {
                    slot.classList.remove('border-orange-500', 'bg-orange-50');
                    slot.classList.add('border-gray-200');
                });
                
                timeSlot.classList.remove('border-gray-200');
                timeSlot.classList.add('border-orange-500', 'bg-orange-50');
                selectedTime = timeSlot.dataset.time;
                
                updateSummary();
            });
        });

        // Reason selection
        document.getElementById('cancellation-reason').addEventListener('change', (e) => {
            selectedReason = e.target.value;
            updateSummary();
        });

        // Update summary and enable/disable confirm button
        const updateSummary = () => {
            const summary = document.getElementById('cancellation-summary');
            const details = document.getElementById('summary-details');
            
            if (selectedType && selectedDates.length > 0 && selectedReason) {
                let summaryText = '';
                
                if (selectedType === 'single') {
                    summaryText = `Cancel ${selectedTime || 'selected'} tour on ${formatDate(selectedDates[0])}`;
                    if (selectedTime) {
                        summaryText += ` - affecting approximately 15 bookings`;
                    }
                } else if (selectedType === 'fullday') {
                    summaryText = `Cancel all tours on ${formatDate(selectedDates[0])} - affecting approximately 53 bookings`;
                } else if (selectedType === 'range') {
                    summaryText = `Cancel tours from ${formatDate(selectedDates[0])} to ${formatDate(selectedDates[selectedDates.length - 1])} - affecting approximately ${selectedDates.length * 53} bookings`;
                }
                
                summaryText += `<br><strong>Reason:</strong> ${getReasonText(selectedReason)}`;
                summaryText += `<br><strong>VIP Customers:</strong> Includes Brent (+13109209114) - will receive priority voice call`;
                
                details.innerHTML = summaryText;
                summary.classList.remove('hidden');
                
                // Enable confirm button
                const validSelection = selectedType && selectedDates.length > 0 && selectedReason &&
                    (selectedType !== 'single' || selectedTime);
                confirmBtn.disabled = !validSelection;
            } else {
                summary.classList.add('hidden');
                confirmBtn.disabled = true;
            }
        };

        // Confirm cancellation
        confirmBtn.addEventListener('click', async () => {
            confirmBtn.disabled = true;
            confirmBtn.textContent = 'Processing...';
            
            try {
                const response = await fetch('/cancellation/manual', {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json'
                    },
                    body: JSON.stringify({
                        type: selectedType,
                        dates: selectedDates,
                        time: selectedTime,
                        reason: selectedReason
                    })
                });
                
                const result = await response.json();
                
                if (result.success) {
                    // Add manual cancellation to action feed
                    this.mockActions.unshift({
                        time: new Date().toLocaleTimeString('en-US', {
                            hour: '2-digit',
                            minute: '2-digit'
                        }),
                        action: `Manual cancellation triggered: ${getReasonText(selectedReason)}`,
                        type: 'decision'
                    });
                    
                    this.updateActionsLog();
                    closeModal();
                    
                    // Show success notification
                    this.showNotification('Cancellation triggered successfully! Processing affected bookings...', 'success');
                } else {
                    this.showNotification('Failed to trigger cancellation. Please try again.', 'error');
                }
            } catch (error) {
                console.error('Cancellation error:', error);
                this.showNotification('Network error. Please try again.', 'error');
            } finally {
                confirmBtn.disabled = false;
                confirmBtn.textContent = 'Trigger Cancellation';
            }
        });

        // Helper functions
        const formatDate = (dateStr) => {
            const date = new Date(dateStr);
            return date.toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' });
        };

        const getReasonText = (reason) => {
            const reasons = {
                'weather': 'Severe Weather Conditions',
                'equipment': 'Equipment Maintenance',
                'safety': 'Safety Concerns',
                'emergency': 'Emergency Situation',
                'other': 'Other'
            };
            return reasons[reason] || reason;
        };
    }

    showNotification(message, type = 'info') {
        // Create notification element
        const notification = document.createElement('div');
        notification.className = `fixed top-4 right-4 p-4 rounded-lg shadow-lg z-50 transition-all duration-300 ${
            type === 'success' ? 'bg-green-500 text-white' :
            type === 'error' ? 'bg-red-500 text-white' :
            'bg-blue-500 text-white'
        }`;
        notification.textContent = message;
        
        document.body.appendChild(notification);
        
        // Remove after 5 seconds
        setTimeout(() => {
            notification.remove();
        }, 5000);
    }
}

// Initialize dashboard when page loads
document.addEventListener('DOMContentLoaded', () => {
    const dashboard = new RaincheckDashboard();
    dashboard.initializeModalHandlers();
});