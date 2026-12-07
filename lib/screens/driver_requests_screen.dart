import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../widgets/live_map_view.dart'; // Import para sa totoong mapa

class DriverRequestsScreen extends StatefulWidget {
  const DriverRequestsScreen({super.key});

  @override
  State<DriverRequestsScreen> createState() => _DriverRequestsScreenState();
}

class _DriverRequestsScreenState extends State<DriverRequestsScreen> {
  bool _isOnline = true;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // ==========================================
          // HEADER
          // ==========================================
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      ),
                    ),
                    // ONLINE TOGGLE
                    Switch(
                      value: _isOnline,
                      onChanged: (val) {
                        setState(() {
                          _isOnline = val;
                        });
                      },
                      activeColor: Colors.white,
                      activeTrackColor: const Color(0xFF1B8A5A),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Driver Dispatch',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  _isOnline ? 'Online · Receiving demo requests' : 'Offline',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ==========================================
          // MAP PREVIEW
          // ==========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Presentation demo · dispatch, routes and fares are simulated.',
                  style: TextStyle(color: AppColors.textGrey, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const LiveMapView(height: 200),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ==========================================
          // INFO CARDS
          // ==========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                // DISPATCH & PASSENGERS
                _buildInfoCard(
                  title: 'Dispatch & passengers',
                  content: 'No incoming requests',
                ),
                const SizedBox(height: 16),

                // ECO METER
                _buildInfoCard(
                  title: 'Eco meter · estimates',
                  content: 'No assigned route yet. Fuel savings are not measured in this demo.',
                ),
                const SizedBox(height: 16),

                // RATING
                _buildInfoCard(
                  title: 'Your rating · —',
                  content: 'Rating history',
                  isExpansion: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // ==========================================
  // HELPER WIDGETS
  // ==========================================
  Widget _buildInfoCard({
    required String title,
    required String content,
    bool isExpansion = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (isExpansion) const Icon(Icons.arrow_right, size: 20, color: AppColors.textDark),
              Expanded(
                child: Text(
                  content,
                  style: const TextStyle(color: AppColors.textGrey, fontSize: 13, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}