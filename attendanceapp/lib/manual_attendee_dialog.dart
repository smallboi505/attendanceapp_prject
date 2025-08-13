// lib/manual_attendee_dialog.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ManualAttendeeDialog extends StatefulWidget {
  final String sessionId;
  final VoidCallback onAttendeeAdded;

  const ManualAttendeeDialog({
    super.key,
    required this.sessionId,
    required this.onAttendeeAdded,
  });

  @override
  State<ManualAttendeeDialog> createState() => _ManualAttendeeDialogState();
}

class _ManualAttendeeDialogState extends State<ManualAttendeeDialog> {
  final TextEditingController _nameController = TextEditingController();
  String _statusMessage = '';
  bool _isLoading = false;

  Future<void> _addAttendee() async {
    if (_nameController.text.isEmpty) {
      setState(() {
        _statusMessage = 'Please enter a name.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Adding attendee...';
    });

    final Uri url = Uri.parse('http://localhost:5000/add_manual_attendance');

    // 1. Retrieve the access token from SharedPreferences
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? accessToken = prefs.getString('accessToken');

    if (accessToken == null) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Error: Not authenticated. Please log in again.';
        _isLoading = false;
      });
      return;
    }

    try {
      final http.Response response = await http.post(
        url,
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          // 2. Add the Authorization header with the retrieved token
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(<String, String>{
          'session_id': widget.sessionId,
          'name': _nameController.text,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> result = jsonDecode(response.body);
        if (result['status'] == 'success') {
          setState(() {
            _statusMessage = 'Success: ${result['message']}';
          });
          widget.onAttendeeAdded(); // Notify the parent to refresh the list
          Navigator.of(context).pop(); // Close the dialog
        } else {
          setState(() {
            _statusMessage = 'Error: ${result['message']}';
          });
        }
      } else if (response.statusCode == 401) {
        setState(() {
          _statusMessage = 'Error: Unauthorized. Please log in again.';
        });
      } else {
        setState(() {
          _statusMessage = 'Server responded with an error: ${response.statusCode}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Network Error: Failed to connect to server. Check your connection or server status.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add Attendee Manually', style: TextStyle(color: Theme.of(context).primaryColor)),
      content: SingleChildScrollView(
        child: ListBody(
          children: <Widget>[
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Attendee Name',
                hintText: 'e.g., John Doe',
              ),
            ),
            if (_statusMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _statusMessage,
                  style: TextStyle(
                    color: _statusMessage.contains('Error') ? Colors.red.shade700 : Theme.of(context).primaryColor,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _addAttendee,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Add'),
        ),
      ],
    );
  }
}