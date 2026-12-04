import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FindRidesScreen extends StatefulWidget {
  const FindRidesScreen({super.key});

  @override
  State<FindRidesScreen> createState() => _FindRidesScreenState();
}

class _FindRidesScreenState extends State<FindRidesScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  LatLng _currentCenter = const LatLng(31.6883, 74.1190);
  bool _isLoadingRides = true;
  bool _isLocating = false;
  String? _bookingRideId;
  String _searchQuery = '';
  List _rides = [];

  @override
  void initState() {
    super.initState();
    _loadRides();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _centerOnUserLocation() async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enable location services.')),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied.')),
        );
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final point = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() => _currentCenter = point);
      _mapController.move(point, 14);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not fetch current location.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  Future<void> _loadRides() async {
    setState(() => _isLoadingRides = true);
    try {
      final data = await Supabase.instance.client
          .from('rides')
          .select('*, vehicles(make_model, plate_number, color)')
          .eq('status', 'open')
          .order('departure_time', ascending: true);

      if (!mounted) return;
      setState(() {
        _rides = List.from(data);
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load rides.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingRides = false);
      }
    }
  }

  Future<void> _bookSeat(Map<String, dynamic> ride) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in first.')),
      );
      return;
    }

    final rideId = ride['id'].toString();
    final driverId = ride['driver_id']?.toString();

    if (driverId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot book your own ride.')),
      );
      return;
    }

    setState(() => _bookingRideId = rideId);
    try {
      await Supabase.instance.client.from('bookings').insert({
        'ride_id': rideId,
        'passenger_id': user.id,
        'seats_booked': 1,
        'status': 'pending',
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seat request sent to driver!')),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send booking request.')),
      );
    } finally {
      if (mounted) {
        setState(() => _bookingRideId = null);
      }
    }
  }

  String _formatDeparture(dynamic raw) {
    if (raw == null) return 'Time TBD';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    final local = parsed.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month} • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final filteredRides = _rides.where((item) {
      final ride = Map<String, dynamic>.from(item as Map);
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final origin = (ride['origin_text'] ?? '').toString().toLowerCase();
      final dest = (ride['destination_text'] ?? '').toString().toLowerCase();
      return origin.contains(q) || dest.contains(q);
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _currentCenter,
                  initialZoom: 13,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.uni_carpoolapp',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _currentCenter,
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.location_pin,
                          size: 40,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: FloatingActionButton.small(
                  onPressed: _isLocating ? null : _centerOnUserLocation,
                  child: _isLocating
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.my_location),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              hintText: 'Search pickup or drop-off...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadRides,
            child: _isLoadingRides
                ? const Center(child: CircularProgressIndicator())
                : filteredRides.isEmpty
                ? ListView(
              children: const [
                SizedBox(height: 60),
                Center(child: Text('No open rides available right now.')),
              ],
            )
                : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: filteredRides.length,
              itemBuilder: (context, index) {
                final ride = Map<String, dynamic>.from(
                  filteredRides[index] as Map,
                );
                final id = ride['id'].toString();
                final rawVehicle = ride['vehicles'];
                final vehicle = rawVehicle is Map
                    ? Map<String, dynamic>.from(rawVehicle)
                    : null;
                final carInfo = vehicle != null
                    ? '${vehicle['make_model'] ?? ''} (${vehicle['plate_number'] ?? ''})'
                    : 'Campus Vehicle';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${ride['origin_text'] ?? 'Pickup'}  →  ${ride['destination_text'] ?? 'Drop-off'}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_formatDeparture(ride['departure_time'])} • ${ride['available_seats'] ?? 0} seats • PKR ${ride['fare_per_seat'] ?? 0}/seat',
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          carInfo,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: _bookingRideId == id
                                ? null
                                : () => _bookSeat(ride),
                            child: _bookingRideId == id
                                ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                                : const Text('Book Seat'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}