import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'candidate_list_page.dart';

class CreateRoom extends StatelessWidget {
  const CreateRoom({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Room'),
      ),
      body: const Padding(
        padding: EdgeInsets.all(16.0),
        child: CreateRoomForm(),
      ),
    );
  }
}

class CreateRoomForm extends StatefulWidget {
  const CreateRoomForm({Key? key}) : super(key: key);

  @override
  _CreateRoomFormState createState() => _CreateRoomFormState();
}

class _CreateRoomFormState extends State<CreateRoomForm> {
  final _formKey = GlobalKey<FormState>();
  final _roomNameController = TextEditingController();
  final _timeLimitController = TextEditingController();
  final _maxVotersController = TextEditingController();
  final List<TextEditingController> _candidateControllers = [];

  void _addCandidateField() {
    setState(() {
      _candidateControllers.add(TextEditingController());
    });
  }

  @override
  void dispose() {
    _roomNameController.dispose();
    _timeLimitController.dispose();
    _maxVotersController.dispose();
    for (var controller in _candidateControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _createRoom(BuildContext context) async {
    if (_formKey.currentState!.validate()) {
      var random = Random();
      int roomNumber = random.nextInt(900000) + 100000;

      List<String> candidateNames = _candidateControllers.map((controller) => controller.text).toList();

      int timeLimit = int.parse(_timeLimitController.text);
      int maxVoters = int.parse(_maxVotersController.text);
      DateTime endTime = DateTime.now().add(Duration(seconds: timeLimit));

      await FirebaseFirestore.instance.collection('rooms').doc(roomNumber.toString()).set({
        'room_name': _roomNameController.text,
        'time_limit': timeLimit,
        'max_voters': maxVoters,
        'candidates': candidateNames,
        'created_at': DateTime.now(),
        'end_time': endTime,
        'current_voters': 0, // Initialize current voters count
      });

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CandidateListPage(roomNumber: roomNumber, candidates: candidateNames),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        children: [
          TextFormField(
            controller: _roomNameController,
            decoration: const InputDecoration(labelText: 'Room Name'),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a room name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _timeLimitController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Time Limit (in seconds)'),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a time limit';
              }
              int? timeLimit = int.tryParse(value);
              if (timeLimit == null || timeLimit <= 0 || timeLimit > 1000) {
                return 'Time limit must be between 1 and 1000 seconds';
              }
              return null;
            },
          ),
          TextFormField(
            controller: _maxVotersController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Maximum Voters'),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter the maximum number of voters';
              }
              int? maxVoters = int.tryParse(value);
              if (maxVoters == null || maxVoters <= 0) {
                return 'Maximum voters must be greater than 0';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Add Candidates:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _candidateControllers.length; i++)
            TextFormField(
              controller: _candidateControllers[i],
              decoration: InputDecoration(
                labelText: 'Candidate ${i + 1}',
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter the name of the candidate';
                }
                return null;
              },
            ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _addCandidateField,
            child: const Text('Add Another Candidate'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => _createRoom(context),
            child: const Text('Create Room'),
          ),
        ],
      ),
    );
  }
}
