import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';

class VotePage extends StatefulWidget {
  final String roomNumber;

  const VotePage({required this.roomNumber, Key? key}) : super(key: key);

  @override
  _VotePageState createState() => _VotePageState();
}

class _VotePageState extends State<VotePage> {
  late Future<DocumentSnapshot> _roomData;
  late Timer _timer;
  late DateTime _endTime;
  late int _remainingSeconds;
  bool _showResults = false;
  String _roomName = '';

  @override
  void initState() {
    super.initState();
    _roomData = FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).get();
    _initializeTimer();
    _checkRoomCapacity();
  }

  Future<void> _checkRoomCapacity() async {
    DocumentSnapshot roomSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).get();
    int maxVoters = roomSnapshot['max_voters'];

    QuerySnapshot votesSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).collection('votes').get();
    if (votesSnapshot.size >= maxVoters) {
      _showRoomFullMessage();
    }
  }

  void _showRoomFullMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Room is full'),
          backgroundColor: Colors.red,
        ),
      );
    });
  }

  void _initializeTimer() async {
    DocumentSnapshot roomSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).get();
    _endTime = roomSnapshot['end_time'].toDate();
    _roomName = roomSnapshot['room_name'];

    _updateRemainingTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      _updateRemainingTime();
      if (_remainingSeconds <= 0) {
        timer.cancel();
        await _handleVotingComplete();
      }
    });
  }

  void _updateRemainingTime() {
    setState(() {
      _remainingSeconds = _endTime.difference(DateTime.now()).inSeconds;
      if (_remainingSeconds <= 0) {
        _remainingSeconds = 0;
      }
    });
  }

  Future<void> _castVote(String candidate) async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw 'User not authenticated';
    }

    try {
      DocumentSnapshot voteDoc = await FirebaseFirestore.instance
          .collection('rooms')
          .doc(widget.roomNumber)
          .collection('votes')
          .doc(user.uid)
          .get();

      if (voteDoc.exists) {
        throw 'You have already voted';
      }

      await FirebaseFirestore.instance
          .collection('rooms')
          .doc(widget.roomNumber)
          .collection('votes')
          .doc(user.uid)
          .set({
        'candidate': candidate,
        'voted_at': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You have voted for "$candidate"'),
          backgroundColor: const Color.fromARGB(255, 41, 105, 43),
        ),
      );

      await _handleVotingComplete();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Color.fromARGB(255, 37, 7, 7),
        ),
      );
    }
  }

  Future<void> _handleVotingComplete() async {
    DocumentSnapshot roomSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).get();
    int maxVoters = roomSnapshot['max_voters'];

    QuerySnapshot votesSnapshot = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).collection('votes').get();
    if (votesSnapshot.size >= maxVoters || _remainingSeconds <= 0) {
      final candidates = List<String>.from(roomSnapshot['candidates'] ?? []);
      if (!_showResults) {
        setState(() {
          _showResults = true;
        });

        await Future.delayed(const Duration(seconds: 1));
        await FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).delete();
      }
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vote'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: FutureBuilder<DocumentSnapshot>(
          future: _roomData,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Error fetching room data'));
            }
            if (!snapshot.hasData || !snapshot.data!.exists) {
              return const Center(child: Text('Room does not exist'));
            }

            final roomData = snapshot.data!.data() as Map<String, dynamic>;
            final candidates = List<String>.from(roomData['candidates'] ?? []);

            return Center(
              child: _showResults ? _buildResults(candidates) : _buildVoteForm(candidates),
            );
          },
        ),
      ),
    );
  }

  Widget _buildVoteForm(List<String> candidates) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Room: $_roomName',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Time Remaining: $_remainingSeconds seconds',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        const Text(
          'Candidates:',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        for (var candidate in candidates)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: ElevatedButton(
              onPressed: () async {
                await _castVote(candidate);
              },
              child: Text(candidate),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color.fromARGB(255, 87, 15, 15),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildResults(List<String> candidates) {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance.collection('rooms').doc(widget.roomNumber).collection('votes').get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Error fetching vote results'));
        }

        final votes = snapshot.data?.docs ?? [];
        final voteCounts = Map<String, int>();

        for (var candidate in candidates) {
          voteCounts[candidate] = votes.where((vote) => vote['candidate'] == candidate).length;
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Room: $_roomName',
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
            for (var candidate in candidates)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  '$candidate: ${voteCounts[candidate] ?? 0} votes',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
          ],
        );
      },
    );
  }
}
