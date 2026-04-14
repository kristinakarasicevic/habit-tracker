import 'package:flutter/material.dart';

class HomePage extends StatelessWidget {
  final bool isGuest;

  const HomePage({super.key, this.isGuest = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
      ),
      body: Center(
        child: Text(
          isGuest ? 'Welcome, Guest!' : 'Welcome to Habit Tracker!',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
