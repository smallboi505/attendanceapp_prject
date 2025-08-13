// lib/attendance_log_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'manual_attendee_dialog.dart';

class AttendanceLogPage extends StatefulWidget {
  final String sessionId;
  const AttendanceLogPage({super.key, required this.sessionId});

  @override
  State<AttendanceLogPage> createState() => _AttendanceLogPageState();
}

class _AttendanceLogPageState extends State<AttendanceLogPage> {
  List _attendanceList = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _fetchAttendance();
  }

  Future<void> _fetchAttendance() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? accessToken = prefs.getString('accessToken');

    if (accessToken == null) {
      if (mounted) {
        setState(() {
          _error = 'Authentication failed. Please log in again.';
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final Uri url = Uri.parse('http://localhost:5000/attendance_list/${widget.sessionId}');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $accessToken',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _attendanceList = data['attendance'];
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = data['message'] ?? 'Failed to fetch attendance.';
            _isLoading = false;
          });
        }
      } else if (response.statusCode == 401) {
        setState(() {
          _error = 'Authentication failed. Please log in again.';
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Failed to load attendance: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error fetching attendance: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteAttendance(String attendanceId) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: const Text('Are you sure you want to delete this attendance record?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? accessToken = prefs.getString('accessToken');

      if (accessToken == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Authentication failed. Please log in again.')),
          );
        }
        return;
      }

      try {
        final Uri url = Uri.parse('http://localhost:5000/attendance_log/$attendanceId');
        final response = await http.delete(
          url,
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
            'Authorization': 'Bearer $accessToken',
          },
        );

        if (!mounted) return;

        if (response.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(response.body);
          if (data['status'] == 'success') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(data['message'])),
            );
            _fetchAttendance();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${data['message']}')),
            );
          }
        } else if (response.statusCode == 401) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Authentication failed. Please log in again.')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete attendance: ${response.statusCode}')),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting attendance: $e')),
        );
      }
    }
  }

  void _showAddAttendeeDialog(String sessionId) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return ManualAttendeeDialog(
          sessionId: sessionId,
          onAttendeeAdded: _fetchAttendance,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Logs'),
        actions: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: ElevatedButton.icon(
              icon: Icon(Icons.person_add, color: Theme.of(context).colorScheme.onPrimary),
              label: Text('Add Manually', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
              onPressed: () => _showAddAttendeeDialog(widget.sessionId),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
              ? Center(child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)))
              : _attendanceList.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.person_off, size: 80, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'No attendance logged yet.',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.grey[700]),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Use the camera to log attendees or add them manually.',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            icon: Icon(Icons.person_add, color: Theme.of(context).colorScheme.onPrimary),
                            label: Text('Add Manually', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
                            onPressed: () => _showAddAttendeeDialog(widget.sessionId),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).primaryColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: _attendanceList.length,
                      itemBuilder: (context, index) {
                        final record = _attendanceList[index];
                        String formattedTime;
                        try {
                          final timestamp = DateTime.parse(record['timestamp']);
                          formattedTime = DateFormat('hh:mm a (MMM d, yyyy)').format(timestamp.toLocal());
                        } catch (e) {
                          print('Date parsing error: $e for time: ${record['timestamp']}');
                          formattedTime = 'Invalid Time';
                        }
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12.0),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                                  child: Icon(Icons.person, color: Theme.of(context).primaryColor),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        record['name'] ?? 'N/A',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Logged at: $formattedTime',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (record['method'] == 'manual')
                                  Chip(
                                    label: Text('Manual', style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor)),
                                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                                  )
                                else
                                  Chip(
                                    label: const Text('Camera', style: TextStyle(fontSize: 12, color: Colors.green)),
                                    backgroundColor: Colors.green.withOpacity(0.1),
                                  ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _deleteAttendance(record['_id']),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}