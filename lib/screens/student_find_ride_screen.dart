import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../widgets/live_map_view.dart';
import 'student_my_rides_screen.dart';

class StudentFindRideScreen extends StatefulWidget {
  const StudentFindRideScreen({super.key});

  @override
  State<StudentFindRideScreen> createState() => _StudentFindRideScreenState();
}

class _StudentFindRideScreenState extends State<StudentFindRideScreen> {
  final TextEditingController _pickupController = TextEditingController(text: 'Bitin Junction');
  final TextEditingController _destinationController = TextEditingController(text: 'CMDI Main Campus');

  String? _selectedVehicle = 'Shuttle';
  String? _selectedPassengers = '1 · just me';

  final List<String> _vehicles = ['Shuttle', 'Car', 'Motorcycle'];
  final List<String> _passengers = ['1 · just me', '2 · with a friend', '3 · small group'];

  bool _isBooking = false;
  bool _isSearching = false;
  bool _isLoadingRides = false;
  int _secondsRemaining = 20;
  Timer? _timer;

  List<Map<String, dynamic>> _availableRides = [];
  Map<String, dynamic>? _selectedRide;
  String? _errorMessage;

  @override
  void dispose() {
    _timer?.cancel();
    _pickupController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _fetchAvailableRides();
  }

  Future<void> _fetchAvailableRides() async {
    setState(() {
      _isLoadingRides = true;
      _errorMessage = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('rides')
          .select('''
            id,
            pickup_location,
            dropoff_location,
            departure_time,
            available_seats,
            price_per_seat,
            vehicle_type,
            status,
            driver_id,
            profiles:driver_id (
              full_name,
              contact_number
            )
          ''')
          .eq('status', 'active')
          .gte('departure_time', DateTime.now().toIso8601String())
          .order('departure_time', ascending: true);

      if (mounted) {
        setState(() {
          _availableRides = List<Map<String, dynamic>>.from(response);
          _isLoadingRides = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load rides: $e';
          _isLoadingRides = false;
        });
      }
    }
  }

  void _startBooking() {
    if (_pickupController.text.isEmpty || _destinationController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter pickup and destination')),
      );
      return;
    }

    // Filter rides matching the route
    _filterAndShowRides();
  }

  void _filterAndShowRides() {
    setState(() {
      _isBooking = true;
      _secondsRemaining = 20;
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        if (mounted) setState(() => _isBooking = false);
      }
    });
  }

  void _cancelBooking() {
    _timer?.cancel();
    setState(() {
      _isBooking = false;
      _secondsRemaining = 20;
      _selectedRide = null;
    });
  }

  Future<void> _bookRide(Map<String, dynamic> ride) async {
    setState(() => _isSearching = true);

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Create booking
      await Supabase.instance.client.from('bookings').insert({
        'ride_id': ride['id'],
        'student_id': user.id,
        'seats_booked': 1,
        'status': 'pending',
      });

      // Decrease available seats
      await Supabase.instance.client
          .from('rides')
          .update({'available_seats': (ride['available_seats'] as int) - 1})
          .eq('id', ride['id']);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking requested! Waiting for driver confirmation.'), backgroundColor: Colors.green),
        );
        _cancelBooking();
        // Optionally navigate to My Rides
        // Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentMyRidesScreen()));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Booking failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(color: AppColors.headerNavy),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Book a Ride',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Set your route. We\'ll find your driver.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // MAP
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tap "Find Rides" to search for available trips.',
                  style: TextStyle(color: AppColors.textGrey, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const LiveMapView(height: 200),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // FORM OR BOOKING STATUS
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _isBooking ? _buildRidesListCard() : _buildFormCard(),
          ),

          const SizedBox(height: 24),

          // RATING SECTION
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _buildInfoCard(
              title: 'Your rating · —',
              content: 'Rating history',
              isExpansion: true,
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // FORM CARD
  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel('Pickup address'),
          TextField(controller: _pickupController, decoration: _inputDecoration()),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity, height: 48,
            child: OutlinedButton.icon(
              onPressed: () {
                // TODO: Use geolocator to get current location
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Current location feature coming soon')),
                );
              },
              icon: const Icon(Icons.my_location, size: 18),
              label: const Text('Use current location'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryPurple,
                side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _buildLabel('Destination'),
          TextField(controller: _destinationController, decoration: _inputDecoration()),
          const SizedBox(height: 20),
          _buildLabel('Vehicle type'),
          DropdownButtonFormField<String>(
            value: _selectedVehicle, decoration: _inputDecoration(),
            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
            items: _vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (val) => setState(() => _selectedVehicle = val),
          ),
          const SizedBox(height: 20),
          _buildLabel('Passengers'),
          DropdownButtonFormField<String>(
            value: _selectedPassengers, decoration: _inputDecoration(),
            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
            items: _passengers.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
            onChanged: (val) => setState(() => _selectedPassengers = val),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity, height: 56,
            child: ElevatedButton(
              onPressed: _startBooking,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Find Rides', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  // RIDES LIST CARD
  Widget _buildRidesListCard() {
    if (_isLoadingRides) {
      return _buildLoadingCard();
    }

    if (_errorMessage != null) {
      return _buildErrorCard();
    }

    // Filter rides based on search criteria
    final filteredRides = _availableRides.where((ride) {
      final pickup = ride['pickup_location']?.toString().toLowerCase() ?? '';
      final dropoff = ride['dropoff_location']?.toString().toLowerCase() ?? '';
      final vehicle = ride['vehicle_type']?.toString().toLowerCase() ?? '';
      final searchPickup = _pickupController.text.toLowerCase();
      final searchDropoff = _destinationController.text.toLowerCase();
      final searchVehicle = _selectedVehicle?.toLowerCase() ?? '';

      return (pickup.contains(searchPickup) || searchPickup.isEmpty) &&
             (dropoff.contains(searchDropoff) || searchDropoff.isEmpty) &&
             (vehicle.contains(searchVehicle) || searchVehicle.isEmpty) &&
             (ride['available_seats'] as int? ?? 0) > 0;
    }).toList();

    if (filteredRides.isEmpty) {
      return _buildNoRidesCard();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Available Rides', style: TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.w800)),
              Text('${_secondsRemaining}s', style: const TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          if (filteredRides.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No matching rides found', style: TextStyle(color: AppColors.textGrey)),
            ))
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredRides.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final ride = filteredRides[index];
                final driver = ride['profiles'] as Map<String, dynamic>?;
                return _buildRideTile(ride, driver);
              },
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity, height: 48,
            child: OutlinedButton(
              onPressed: _cancelBooking,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryPurple,
                side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Cancel search', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRideTile(Map<String, dynamic> ride, Map<String, dynamic>? driver) {
    final pickup = ride['pickup_location'] ?? '';
    final dropoff = ride['dropoff_location'] ?? '';
    final departureTime = DateTime.tryParse(ride['departure_time'] ?? '');
    final availableSeats = ride['available_seats'] ?? 0;
    final price = ride['price_per_seat'] ?? 0;
    final vehicleType = ride['vehicle_type'] ?? '';
    final driverName = driver?['full_name'] ?? 'Unknown Driver';

    return InkWell(
      onTap: () => _bookRide(ride),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F1FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    vehicleType == 'Motorcycle' ? Icons.two_wheeler : Icons.directions_car,
                    color: AppColors.primaryPurple,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$pickup → $dropoff',
                          style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
                      Text('$vehicleType · Driver: $driverName',
                          style: const TextStyle(color: AppColors.textGrey, fontSize: 12)),
                    ],
                  ),
                ),
                if (_isSearching)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F8F0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('$availableSeats seats left', style: const TextStyle(color: Color(0xFF1B8A5A), fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  departureTime != null
                      ? 'Departs ${departureTime.hour.toString().padLeft(2, '0')}:${departureTime.minute.toString().padLeft(2, '0')}'
                      : 'Time TBD',
                  style: const TextStyle(color: AppColors.textGrey, fontSize: 12),
                ),
                Text(
                  '₱${price.toStringAsFixed(2)} / seat',
                  style: const TextStyle(color: AppColors.primaryPurple, fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 12),
          Text(_errorMessage!, style: const TextStyle(color: AppColors.textDark, fontSize: 14), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _fetchAvailableRides,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple),
            child: const Text('Retry', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildNoRidesCard() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          const Icon(Icons.directions_car_outlined, color: AppColors.textGrey, size: 48),
          const SizedBox(height: 12),
          const Text('No rides available', style: TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Try adjusting your search or check back later', style: TextStyle(color: AppColors.textGrey), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _cancelBooking,
            child: const Text('Back to search'),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingDetailRow(String text) {
    return Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 13, height: 1.5));
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFFFAFAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryPurple)),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildFareRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: isTotal ? AppColors.textDark : AppColors.textGrey, fontSize: 13, fontWeight: isTotal ? FontWeight.bold : FontWeight.normal)),
          Text(value, style: TextStyle(color: isTotal ? AppColors.primaryPurple : AppColors.textDark, fontSize: 13, fontWeight: isTotal ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required String title, required String content, bool isExpansion = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              if (isExpansion) const Icon(Icons.arrow_right, size: 20, color: AppColors.textDark),
              Text(content, style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }
}