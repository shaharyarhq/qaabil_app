import 'package:flutter/material.dart';

import 'courses_screen.dart';
import 'past_papers_screen.dart';
import 'profile_screen.dart';
import 'my_learning_screen.dart';

/// Keeps each tab's state, including the course search and scroll position.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedTab,
        children: [
          const CoursesScreen(),
          MyLearningScreen(
            active: _selectedTab == 1,
            onBrowseCourses: () => setState(() => _selectedTab = 0),
          ),
          PastPapersScreen(
            active: _selectedTab == 2,
            onBrowseCourses: () => setState(() => _selectedTab = 0),
          ),
          ProfileScreen(
            onBrowseCourses: () => setState(() => _selectedTab = 0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Courses',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school_rounded),
            label: 'My Learning',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Past Papers',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
