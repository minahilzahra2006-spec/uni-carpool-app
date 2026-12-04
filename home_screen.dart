import 'package:flutter/material.dart';
import 'find_rides_screen.dart';
import 'my_rides_screen.dart';
import 'post_ride_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  Widget _buildTabContent() {
    switch (_selectedIndex) {
      case 0:
        return const FindRidesScreen();
      case 1:
        return const PostRideScreen();
      case 2:
        return const MyRidesScreen();
      case 3:
      default:
        return const ProfileScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Uni Carpool', 'Post a Ride', 'My Rides', 'Profile'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        centerTitle: true,
      ),
      body: SafeArea(child: _buildTabContent()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Rides',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Post',
          ),
          NavigationDestination(
            icon: Icon(Icons.commute_outlined),
            selectedIcon: Icon(Icons.commute),
            label: 'My Rides',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}