import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PostRideScreen extends StatefulWidget {
  const PostRideScreen({super.key});

  @override
  State<PostRideScreen> createState() => _PostRideScreenState();
}

class _PostRideScreenState extends State<PostRideScreen> {
  final _vehicleFormKey = GlobalKey<FormState>();
  final _modelController = TextEditingController();
  final _plateController = TextEditingController();
  final _colorController = TextEditingController();
  int _seats = 3;

  final _rideFormKey = GlobalKey<FormState>();
  final _originController = TextEditingController();
  final _destinationController = TextEditingController();
  final _fareController = TextEditingController(text: '150');
  int _availableSeats = 2;
  DateTime _departureDateTime = DateTime.now().add(const Duration(hours: 2));

  bool _isSavingVehicle = false;
  bool _isLoadingVehicles = true;
  bool _isPostingRide = false;
  List _vehicles=[];
  String? _selectedVehicleId;

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _modelController.dispose();
    _plateController.dispose();
    _colorController.dispose();
    _originController.dispose();
    _destinationController.dispose();
    _fareController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingVehicles = false);
      return;
    }

    setState(() => _isLoadingVehicles = true);
    try {
      final data = await Supabase.instance.client
          .from('vehicles')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final list = List.from(data);
      if (!mounted) return;
      setState(() {
        _vehicles = list;
        if (list.isNotEmpty && _selectedVehicleId == null) {
          _selectedVehicleId = list.first['id'].toString();
        }
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingVehicles = false);
      }
    }
  }

  Future<void> _addVehicle() async {
    if (!_vehicleFormKey.currentState!.validate()) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in first.')),
      );
      return;
    }

    setState(() => _isSavingVehicle = true);
    try {
      final inserted = await Supabase.instance.client
          .from('vehicles')
          .insert({
        'user_id': user.id,
        'make_model': _modelController.text.trim(),
        'plate_number': _plateController.text.trim().toUpperCase(),
        'color': _colorController.text.trim(),
        'seats': _seats,
      })
          .select()
          .single();

      _modelController.clear();
      _plateController.clear();
      _colorController.clear();
      setState(() => _seats = 3);

      await _loadVehicles();
      if (!mounted) return;
      setState(() {
        _selectedVehicleId = inserted['id'].toString();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vehicle added successfully!')),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add vehicle.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingVehicle = false);
      }
    }
  }

  Future<void> _pickDepartureDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _departureDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureDateTime),
    );
    if (time == null || !mounted) return;

    setState(() {
      _departureDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _postRide() async {
    if (!_rideFormKey.currentState!.validate()) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in first.')),
      );
      return;
    }

    if (_selectedVehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add or select a vehicle first.')),
      );
      return;
    }

    final fare = int.tryParse(_fareController.text.trim()) ?? 0;

    setState(() => _isPostingRide = true);
    try {
      await Supabase.instance.client.from('rides').insert({
        'driver_id': user.id,
        'vehicle_id': _selectedVehicleId,
        'origin_text': _originController.text.trim(),
        'destination_text': _destinationController.text.trim(),
        'departure_time': _departureDateTime.toUtc().toIso8601String(),
        'available_seats': _availableSeats,
        'fare_per_seat': fare,
        'status': 'open',
      });

      _originController.clear();
      _destinationController.clear();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride posted successfully!')),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not post ride. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isPostingRide = false);
      }
    }
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year} • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Offer a Campus Ride',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          if (_isLoadingVehicles)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_vehicles.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No vehicle added yet. Add your car/bike below to post a ride.',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
            )
          else
            DropdownButtonFormField<String>(
              value: _selectedVehicleId,
              decoration: const InputDecoration(
                labelText: 'Select Vehicle',
                prefixIcon: Icon(Icons.directions_car_outlined),
                border: OutlineInputBorder(),
              ),
              items: _vehicles.map((v) {
                final id = v['id'].toString();
                final label =
                    '${v['make_model'] ?? 'Vehicle'} (${v['plate_number'] ?? ''})';
                return DropdownMenuItem<String>(
                  value: id,
                  child: Text(label, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: (val) => setState(() => _selectedVehicleId = val),
            ),
          const SizedBox(height: 14),
          Form(
            key: _rideFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _originController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Pickup Location',
                    hintText: 'e.g. Johar Town / DHA Phase 5',
                    prefixIcon: Icon(Icons.my_location_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter pickup location' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _destinationController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Drop-off Location',
                    hintText: 'e.g. NUML Campus Gate 2',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter drop-off location' : null,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDepartureDateTime,
                  icon: const Icon(Icons.schedule),
                  label: Text('Departure: ${_formatDateTime(_departureDateTime)}'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _availableSeats,
                        decoration: const InputDecoration(
                          labelText: 'Seats',
                          prefixIcon: Icon(Icons.airline_seat_recline_normal),
                          border: OutlineInputBorder(),
                        ),
                        items: const [1, 2, 3, 4, 5]
                            .map((s) => DropdownMenuItem(value: s, child: Text('$s')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _availableSeats = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _fareController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Fare / Seat (PKR)',
                          prefixIcon: Icon(Icons.payments_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 0) return 'Enter valid fare';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isPostingRide ? null : _postRide,
                  icon: _isPostingRide
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.send),
                  label: Text(_isPostingRide ? 'Publishing...' : 'Post Ride'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'Add a New Vehicle',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _vehicleFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _modelController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Car / Bike Model',
                    hintText: 'e.g. Suzuki Alto / Honda Civic',
                    prefixIcon: Icon(Icons.time_to_leave_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter vehicle model' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _plateController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Number Plate',
                    hintText: 'e.g. LEA-1234',
                    prefixIcon: Icon(Icons.confirmation_number_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter plate number' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _colorController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Color',
                    hintText: 'e.g. Silver, Black, White',
                    prefixIcon: Icon(Icons.palette_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter color' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _seats,
                  decoration: const InputDecoration(
                    labelText: 'Total Passenger Seats',
                    prefixIcon: Icon(Icons.event_seat_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: const [1, 2, 3, 4, 5, 6]
                      .map((s) => DropdownMenuItem(value: s, child: Text('$s Seats')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _seats = v);
                  },
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isSavingVehicle ? null : _addVehicle,
                  icon: _isSavingVehicle
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.add),
                  label: Text(_isSavingVehicle ? 'Saving...' : 'Save Vehicle'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}