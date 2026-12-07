import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';

class StudentMyRidesScreen extends StatefulWidget {
  final VoidCallback onBookRide;

  const StudentMyRidesScreen({super.key, required this.onBookRide});

  @override
  State<StudentMyRidesScreen> createState() => _StudentMyRidesScreenState();
}

class _StudentMyRidesScreenState extends State<StudentMyRidesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _currentBookings = [];
  List<Map<String, dynamic>> _pendingBookings = [];
  List<Map<String, dynamic>> _pastBookings = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchBookings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      final response = await Supabase.instance.client
          .from('bookings')
          .select('''
            id,
            seats_booked,
            status,
            created_at,
            rides:ride_id (
              id,
              pickup_location,
              dropoff_location,
              departure_time,
              vehicle_type,
              price_per_seat,
              status,
              driver_id,
              profiles:driver_id (
                full_name,
                contact_number
              )
            )
          ''')
          .eq('student_id', user.id)
          .order('created_at', ascending: false);

      final bookings = List<Map<String, dynamic>>.from(response);

      if (mounted) {
        setState(() {
          _currentBookings = bookings.where((b) {
            final ride = b['rides'];
            if (ride == null) return false;
            final rideStatus = ride['status'];
            final bookingStatus = b['status'];
            return rideStatus == 'active' && bookingStatus == 'confirmed';
          }).toList();

          _pendingBookings = bookings.where((b) {
            final bookingStatus = b['status'];
            return bookingStatus == 'pending';
          }).toList();

          _pastBookings = bookings.where((b) {
            final ride = b['rides'];
            if (ride == null) return false;
            final rideStatus = ride['status'];
            final bookingStatus = b['status'];
            return rideStatus == 'completed' || bookingStatus == 'cancelled' || bookingStatus == 'completed';
          }).toList();

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load rides: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _fetchBookings,
      child: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(
              color: AppColors.headerNavy,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Rides',
                  style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Current rides, pending requests, and trip history',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // TAB BAR
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F1F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorPadding: const EdgeInsets.all(4),
                labelColor: AppColors.primaryPurple,
                unselectedLabelColor: AppColors.textGrey,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                dividerColor: Colors.transparent,
                tabs: [
                  Tab(text: 'Current\n${_currentBookings.length}'),
                  Tab(text: 'Pending\n${_pendingBookings.length}'),
                  Tab(text: 'Past\n${_pastBookings.length}'),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // TAB CONTENT
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? _buildErrorState()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildCurrentTab(),
                          _buildPendingTab(),
                          _buildPastTab(),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 12),
            Text(_errorMessage!, style: const TextStyle(color: AppColors.textDark, fontSize: 14), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchBookings,
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // TAB 1: CURRENT (Confirmed active rides)
  Widget _buildCurrentTab() {
    if (_currentBookings.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            _buildEmptyState(
              icon: Icons.route_outlined,
              title: 'No current trips',
              subtitle: 'Your confirmed rides will appear here.',
            ),
            const SizedBox(height: 20),
            _buildBookRideButton(),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _currentBookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final booking = _currentBookings[index];
        final ride = booking['rides'] as Map<String, dynamic>?;
        return _buildRideCard(booking, ride, isCurrent: true);
      },
    );
  }

  // TAB 2: PENDING (Waiting for driver)
  Widget _buildPendingTab() {
    if (_pendingBookings.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            _buildEmptyState(
              icon: Icons.hourglass_empty,
              title: 'No pending requests',
              subtitle: 'Bookings waiting for driver confirmation.',
            ),
            const SizedBox(height: 20),
            _buildBookRideButton(),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _pendingBookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final booking = _pendingBookings[index];
        final ride = booking['rides'] as Map<String, dynamic>?;
        return _buildRideCard(booking, ride, isCurrent: false);
      },
    );
  }

  // TAB 3: PAST (Completed/Cancelled)
  Widget _buildPastTab() {
    if (_pastBookings.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            _buildEmptyState(
              icon: Icons.history,
              title: 'No past rides',
              subtitle: 'Your ride history will appear here.',
            ),
            const SizedBox(height: 20),
            _buildBookRideButton(),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _pastBookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final booking = _pastBookings[index];
        final ride = booking['rides'] as Map<String, dynamic>?;
        return _buildRideCard(booking, ride, isCurrent: false, isPast: true);
      },
    );
  }

  Widget _buildRideCard(Map<String, dynamic> booking, Map<String, dynamic>? ride, {required bool isCurrent, bool isPast = false}) {
    if (ride == null) return const SizedBox();

    final pickup = ride['pickup_location'] ?? '';
    final dropoff = ride['dropoff_location'] ?? '';
    final departureTime = DateTime.tryParse(ride['departure_time'] ?? '');
    final vehicleType = ride['vehicle_type'] ?? '';
    final price = ride['price_per_seat'] ?? 0;
    final seatsBooked = booking['seats_booked'] ?? 1;
    final driver = ride['profiles'] as Map<String, dynamic>?;
    final driverName = driver?['full_name'] ?? 'Unknown Driver';
    final rideStatus = ride['status'] ?? '';
    final bookingStatus = booking['status'] ?? '';

    Color statusColor;
    String statusText;
    if (isPast) {
      statusColor = bookingStatus == 'cancelled' ? Colors.red : const Color(0xFF1B8A5A);
      statusText = bookingStatus == 'cancelled' ? 'Cancelled' : 'Completed';
    } else if (bookingStatus == 'pending') {
      statusColor = Colors.orange;
      statusText = 'Pending';
    } else {
      statusColor = const Color(0xFF1B8A5A);
      statusText = 'Confirmed';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '$pickup → $dropoff',
                  style: const TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$vehicleType · Driver: $driverName · $seatsBooked seat${seatsBooked > 1 ? 's' : ''}',
            style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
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
                '₱${(price * seatsBooked).toStringAsFixed(2)} total',
                style: const TextStyle(color: AppColors.primaryPurple, fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          if (isCurrent) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      // TODO: Open chat with driver
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Chat feature coming soon')),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryPurple,
                      side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Message Driver'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // TODO: View ride details/tracking
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Live tracking coming soon')),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Track Ride'),
                  ),
                ),
              ],
            ),
          ] else if (bookingStatus == 'pending') ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _cancelBooking(booking['id']),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Cancel Request', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _cancelBooking(String bookingId) async {
    try {
      await Supabase.instance.client
          .from('bookings')
          .update({'status': 'cancelled'})
          .eq('id', bookingId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking cancelled'), backgroundColor: Colors.green),
        );
        _fetchBookings();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: AppColors.primaryPurple, size: 32),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildBookRideButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: widget.onBookRide,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPurple,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: const Text('Book a ride', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}