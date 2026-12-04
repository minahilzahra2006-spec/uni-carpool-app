import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  bool _isLoading = true;
  String? _busyBookingId;
  List _myBookings = [];
  List _offeredRides = [];

  @override
  void initState() {
    super.initState();
    _loadMyRides();
  }

  Future<void> _loadMyRides() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final bookingsData = await Supabase.instance.client
          .from('bookings')
          .select('*, rides(id, driver_id, origin_text, destination_text, departure_time, fare_per_seat, status)')
          .eq('passenger_id', user.id)
          .order('created_at', ascending: false);

      final ridesData = await Supabase.instance.client
          .from('rides')
          .select('*, bookings(id, passenger_id, seats_booked, status)')
          .eq('driver_id', user.id)
          .order('departure_time', ascending: false);

      if (!mounted) return;
      setState(() {
        _myBookings = List.from(bookingsData);
        _offeredRides = List.from(ridesData);
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load your rides.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateBookingStatus({
    required Map<String, dynamic> booking,
    required Map<String, dynamic> ride,
    required String newStatus,
  }) async {
    final bookingId = booking['id'].toString();
    setState(() => _busyBookingId = bookingId);

    try {
      await Supabase.instance.client
          .from('bookings')
          .update({'status': newStatus})
          .eq('id', bookingId);

      if (newStatus == 'accepted') {
        final seatsBooked = (booking['seats_booked'] as num?)?.toInt() ?? 1;
        final currentSeats = (ride['available_seats'] as num?)?.toInt() ?? 0;
        final updatedSeats =
        (currentSeats - seatsBooked) < 0 ? 0 : (currentSeats - seatsBooked);

        await Supabase.instance.client
            .from('rides')
            .update({
          'available_seats': updatedSeats,
          'status': updatedSeats == 0 ? 'full' : 'open',
        })
            .eq('id', ride['id']);
      }

      await _loadMyRides();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking $newStatus!')),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update booking.')),
      );
    } finally {
      if (mounted) {
        setState(() => _busyBookingId = null);
      }
    }
  }

  Future<void> _openChatSheet({
    required String rideId,
    required String otherUserId,
    required String title,
  }) async {
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) return;

    final msgController = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return FutureBuilder(
              future: Supabase.instance.client
                  .from('messages')
                  .select()
                  .eq('ride_id', rideId)
                  .order('created_at', ascending: true),
              builder: (context, snapshot) {
                final msgs = snapshot.hasData
                    ? List.from(snapshot.data as List)
                    : [];

                return Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 16,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                  ),
                  child: SizedBox(
                    height: 380,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Chat • $title',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const Divider(),
                        Expanded(
                          child: msgs.isEmpty
                              ? const Center(child: Text('No messages yet. Say hi!'))
                              : ListView.builder(
                            itemCount: msgs.length,
                            itemBuilder: (_, i) {
                              final m = Map<String, dynamic>.from(msgs[i] as Map);
                              final isMe =
                                  m['sender_id']?.toString() == currentUser.id;
                              return Align(
                                alignment: isMe
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                        : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(m['body']?.toString() ?? ''),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: msgController,
                                decoration: const InputDecoration(
                                  hintText: 'Type a message...',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: () async {
                                final text = msgController.text.trim();
                                if (text.isEmpty) return;
                                msgController.clear();
                                await Supabase.instance.client
                                    .from('messages')
                                    .insert({
                                  'ride_id': rideId,
                                  'sender_id': currentUser.id,
                                  'receiver_id': otherUserId,
                                  'body': text,
                                });
                                setModalState(() {});
                              },
                              icon: const Icon(Icons.send),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );

    msgController.dispose();
  }

  Future<void> _openRatingDialog({
    required String rideId,
    required String targetUserId,
  }) async {
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) return;

    int selectedStars = 5;
    final commentController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Rate Ride'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      return IconButton(
                        onPressed: () =>
                            setDialogState(() => selectedStars = star),
                        icon: Icon(
                          star <= selectedStars ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: commentController,
                    decoration: const InputDecoration(
                      labelText: 'Comment (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    await Supabase.instance.client.from('ratings').insert({
                      'ride_id': rideId,
                      'rater_id': currentUser.id,
                      'rated_user_id': targetUserId,
                      'stars': selectedStars,
                      'comment': commentController.text.trim(),
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Rating submitted!')),
                      );
                    }
                  },
                  child: const Text('Submit'),
                ),
              ],
            );
          },
        );
      },
    );

    commentController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadMyRides,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'My Booked Rides',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_myBookings.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('You have not requested any ride seats yet.'),
              ),
            )
          else
            ..._myBookings.map((item) {
              final b = Map<String, dynamic>.from(item as Map);
              final rawRide = b['rides'];
              final ride = rawRide is Map
                  ? Map<String, dynamic>.from(rawRide)
                  : <String, dynamic>{};
              final rideId = (ride['id'] ?? b['ride_id']).toString();
              final driverId = (ride['driver_id'] ?? '').toString();
              final status = (b['status'] ?? 'pending').toString();

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${ride['origin_text'] ?? 'Pickup'}  →  ${ride['destination_text'] ?? 'Drop-off'}',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text('Status: $status'),
                      if (status == 'accepted' && driverId.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _openChatSheet(
                                rideId: rideId,
                                otherUserId: driverId,
                                title: '${ride['origin_text'] ?? 'Ride'}',
                              ),
                              icon: const Icon(Icons.chat_bubble_outline, size: 18),
                              label: const Text('Chat'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () => _openRatingDialog(
                                rideId: rideId,
                                targetUserId: driverId,
                              ),
                              icon: const Icon(Icons.star_outline, size: 18),
                              label: const Text('Rate'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 20),
          Text(
            'Rides You Offered',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_offeredRides.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('You have not posted any rides yet.'),
              ),
            )
          else
            ..._offeredRides.map((item) {
              final ride = Map<String, dynamic>.from(item as Map);
              final rideId = ride['id'].toString();
              final rawBookings = ride['bookings'];
              final requests = rawBookings is List ? rawBookings : [];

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
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Open Seats: ${ride['available_seats'] ?? 0} • Status: ${ride['status'] ?? 'open'}',
                      ),
                      if (requests.isNotEmpty) ...[
                        const Divider(height: 18),
                        const Text(
                          'Seat Requests:',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ...requests.map((reqItem) {
                          final req = Map<String, dynamic>.from(reqItem as Map);
                          final reqId = req['id'].toString();
                          final passengerId = (req['passenger_id'] ?? '').toString();
                          final reqStatus = (req['status'] ?? 'pending').toString();

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Passenger: ${passengerId.length > 6 ? passengerId.substring(0, 6) : passengerId} • $reqStatus',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (reqStatus == 'pending') ...[
                                  TextButton(
                                    onPressed: _busyBookingId == reqId
                                        ? null
                                        : () => _updateBookingStatus(
                                      booking: req,
                                      ride: ride,
                                      newStatus: 'rejected',
                                    ),
                                    child: const Text('Reject'),
                                  ),
                                  FilledButton(
                                    onPressed: _busyBookingId == reqId
                                        ? null
                                        : () => _updateBookingStatus(
                                      booking: req,
                                      ride: ride,
                                      newStatus: 'accepted',
                                    ),
                                    child: const Text('Accept'),
                                  ),
                                ] else if (reqStatus == 'accepted' &&
                                    passengerId.isNotEmpty) ...[
                                  IconButton(
                                    onPressed: () => _openChatSheet(
                                      rideId: rideId,
                                      otherUserId: passengerId,
                                      title: '${ride['origin_text'] ?? 'Ride'}',
                                    ),
                                    icon: const Icon(Icons.chat_bubble_outline),
                                  ),
                                  IconButton(
                                    onPressed: () => _openRatingDialog(
                                      rideId: rideId,
                                      targetUserId: passengerId,
                                    ),
                                    icon: const Icon(Icons.star_outline),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}