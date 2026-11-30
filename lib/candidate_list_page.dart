import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class CandidateListPage extends StatefulWidget {
  final int roomNumber;
  final List<String> candidates;

  const CandidateListPage({Key? key, required this.roomNumber, required this.candidates}) : super(key: key);

  @override
  _CandidateListPageState createState() => _CandidateListPageState();
}

class _CandidateListPageState extends State<CandidateListPage> {
  late DateTime _endTime;
  late int _remainingSeconds;
  late Timer _timer;
  bool _showResults = false;
  String _roomName = '';

  @override
  void initState() {
    super.initState();
    _remainingSeconds = 0; // Initialize with a default value
    _initializeTimer();
  }

  void _initializeTimer() async {
    DocumentSnapshot roomSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber.toString()).get();
    _endTime = roomSnapshot['end_time'].toDate();
    _roomName = roomSnapshot['room_name']; // Fetch room name

    _updateRemainingTime();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      _updateRemainingTime();
      if (_remainingSeconds <= 0) {
        timer.cancel();
        _showVoteResults();
      }
    });
  }

  void _updateRemainingTime() {
    setState(() {
      if (_endTime.isBefore(DateTime.now())) {
        _remainingSeconds = 0; // Time has already passed
      } else {
        _remainingSeconds = _endTime.difference(DateTime.now()).inSeconds;
      }
    });
  }

  Future<void> _showVoteResults() async {
    setState(() {
      _showResults = true;
    });
    // Delete the room from Firestore
    await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber.toString()).delete();
  }

  @override
  void dispose() {
    if (this.mounted) { // Check if the widget is still mounted
      _timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Candidates List'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: _showResults ? _buildResults() : _buildCandidateList(),
        ),
      ),
    );
  }

  Widget _buildCandidateList() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Room: $_roomName', // Display room name
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Room Number: ${widget.roomNumber}',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          'Time Remaining: $_remainingSeconds seconds',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 24),
        const Text(
          'Candidates:',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...widget.candidates.map((candidate) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Text(
            candidate,
            style: const TextStyle(fontSize: 18),
          ),
        )).toList(),
      ],
    );
  }

  Widget _buildResults() {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('rooms')
          .doc(widget.roomNumber.toString())
          .collection('votes')
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Error fetching vote results'));
        }
        if (!snapshot.hasData) {
          return const Center(child: Text('No votes cast'));
        }

        Map<String, int> voteCounts = {};
        for (var candidate in widget.candidates) {
          voteCounts[candidate] = 0;
        }

        for (var doc in snapshot.data!.docs) {
          String candidate = doc['candidate'];
          voteCounts[candidate] = (voteCounts[candidate] ?? 0) + 1;
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Room: $_roomName', // Display room name
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Vote Results:',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...voteCounts.entries.map((entry) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Text(
                '${entry.key}: ${entry.value} votes',
                style: const TextStyle(fontSize: 18),
              ),
            )).toList(),
          ],
        );
      },
    );
  }
}
