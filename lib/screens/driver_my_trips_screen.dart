import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';

class DriverMyTripsScreen extends StatefulWidget {
  const DriverMyTripsScreen({super.key});

  @override
  State<DriverMyTripsScreen> createState() => _DriverMyTripsScreenState();
}

class _DriverMyTripsScreenState extends State<DriverMyTripsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _currentTrips = [];
  List<Map<String, dynamic>> _pendingTrips = [];
  List<Map<String, dynamic>> _pastTrips = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchTrips();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchTrips() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      final response = await Supabase.instance.client
          .from('rides')
          .select('''
            id,
            pickup_location,
            dropoff_location,
            departure_time,
            available_seats,
            total_seats,
            price_per_seat,
            vehicle_type,
            status,
            created_at
          ''')
          .eq('driver_id', user.id)
          .order('departure_time', ascending: true);

      final rides = List<Map<String, dynamic>>.from(response);

      if (mounted) {
        setState(() {
          _currentTrips = rides.where((r) => r['status'] == 'active').toList();
          _pendingTrips = rides.where((r) => r['status'] == 'pending').toList();
          _pastTrips = rides.where((r) => r['status'] == 'completed' || r['status'] == 'cancelled').toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load trips: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateRideStatus(String rideId, String newStatus) async {
    try {
      await Supabase.instance.client
          .from('rides')
          .update({'status': newStatus})
          .eq('id', rideId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ride marked as ${newStatus.capitalize()}'), backgroundColor: Colors.green),
        );
        _fetchTrips();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _fetchTrips,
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
                  'My Trips',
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
                  Tab(text: 'Current\n${_currentTrips.length}'),
                  Tab(text: 'Pending\n${_pendingTrips.length}'),
                  Tab(text: 'Past\n${_pastTrips.length}'),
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
              onPressed: _fetchTrips,
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // TAB 1: CURRENT (Active rides)
  Widget _buildCurrentTab() {
    if (_currentTrips.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: _buildEmptyState(
          icon: Icons.route_outlined,
          title: 'No current trips',
          subtitle: 'Your active trips will appear here.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _currentTrips.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final ride = _currentTrips[index];
        return _buildRideCard(ride, isCurrent: true);
      },
    );
  }

  // TAB 2: PENDING (Waiting for students to book)
  Widget _buildPendingTab() {
    if (_pendingTrips.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: _buildEmptyState(
          icon: Icons.schedule,
          title: 'No pending trips',
          subtitle: 'Trips you posted waiting for bookings.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _pendingTrips.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final ride = _pendingTrips[index];
        return _buildRideCard(ride, isCurrent: false);
      },
    );
  }

  // TAB 3: PAST (Completed/Cancelled)
  Widget _buildPastTab() {
    if (_pastTrips.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: _buildEmptyState(
          icon: Icons.history,
          title: 'No past trips',
          subtitle: 'Your trip history will appear here.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _pastTrips.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final ride = _pastTrips[index];
        return _buildRideCard(ride, isCurrent: false, isPast: true);
      },
    );
  }

  Widget _buildRideCard(Map<String, dynamic> ride, {required bool isCurrent, bool isPast = false}) {
    final pickup = ride['pickup_location'] ?? '';
    final dropoff = ride['dropoff_location'] ?? '';
    final departureTime = DateTime.tryParse(ride['departure_time'] ?? '');
    final availableSeats = ride['available_seats'] ?? 0;
    final totalSeats = ride['total_seats'] ?? ride['available_seats'] ?? 0;
    final vehicleType = ride['vehicle_type'] ?? '';
    final price = ride['price_per_seat'] ?? 0;
    final status = ride['status'] ?? '';
    final bookedSeats = totalSeats - availableSeats;

    Color statusColor;
    String statusText;
    if (isPast) {
      statusColor = status == 'cancelled' ? Colors.red : const Color(0xFF1B8A5A);
      statusText = status == 'cancelled' ? 'Cancelled' : 'Completed';
    } else if (status == 'pending') {
      statusColor = Colors.orange;
      statusText = 'Pending';
    } else {
      statusColor = const Color(0xFF1B8A5A);
      statusText = 'Active';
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
            '$vehicleType · $bookedSeats / $totalSeats seats filled',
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
                '₱${(price * totalSeats).toStringAsFixed(2)} total',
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
                      // TODO: View passenger list
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Passenger list coming soon')),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryPurple,
                      side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Passengers'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _updateRideStatus(ride['id'], 'completed'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B8A5A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Complete Trip'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _updateRideStatus(ride['id'], 'cancelled'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ] else if (status == 'pending') ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _updateRideStatus(ride['id'], 'active'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryPurple,
                      side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Start Trip'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _updateRideStatus(ride['id'], 'cancelled'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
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
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}