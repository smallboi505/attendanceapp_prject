// lib/session_list_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Import this to use SharedPreferences
import 'attendance_log_page.dart';
import 'manual_attendee_dialog.dart';

class SessionListPage extends StatefulWidget {
  const SessionListPage({super.key});

  @override
  State<SessionListPage> createState() => _SessionListPageState();
}

class _SessionListPageState extends State<SessionListPage> {
  List _sessions = [];
  List _filteredSessions = [];
  bool _isLoading = true;
  String _error = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchSessions();
    _searchController.addListener(_filterSessions);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchSessions() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? token = prefs.getString('accessToken');

    if (token == null) {
      if (mounted) {
        setState(() {
          _error = 'Authentication failed. Please log in again.';
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final Uri url = Uri.parse('http://localhost:5000/sessions');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $token', // Corrected: Added Authorization header
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _sessions = data['sessions'];
            _filteredSessions = _sessions;
            _isLoading = false;
          });
          _filterSessions();
        } else {
          setState(() {
            _error = data['message'] ?? 'Failed to fetch sessions.';
            _isLoading = false;
          });
        }
      } else if (response.statusCode == 401) {
        // Handle 401 error specifically
        await prefs.remove('accessToken');
        if (mounted) {
          setState(() {
            _error = 'Authentication failed. Please log in again.';
            _isLoading = false;
          });
          // Redirect to the login page if needed
          // Navigator.of(context).pushReplacementNamed('/login');
        }
      } else {
        setState(() {
          _error = 'Failed to load sessions: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error fetching sessions: $e';
        _isLoading = false;
      });
    }
  }

  void _filterSessions() {
    String query = _searchController.text.toLowerCase();
    setState(() {
      _filteredSessions = _sessions.where((session) {
        final courseName = (session['course_name'] ?? '').toLowerCase();
        final lecturerName = (session['lecturer_name'] ?? '').toLowerCase();
        final courseNumber = (session['course_number'] ?? '').toLowerCase();
        final lectureNumber = (session['lecture_sequence_number'] ?? '').toString().toLowerCase();

        return courseName.contains(query) ||
               lecturerName.contains(query) ||
               courseNumber.contains(query) ||
               lectureNumber.contains(query);
      }).toList();
    });
  }

  Future<void> _deleteSession(String sessionId) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: const Text('Are you sure you want to delete this session and all its attendance logs? This action cannot be undone.'),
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
      final String? token = prefs.getString('accessToken');

      if (token == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Authentication failed. Please log in again.')),
          );
        }
        return;
      }

      try {
        final Uri url = Uri.parse('http://localhost:5000/sessions/$sessionId');
        final response = await http.delete(
          url,
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
            'Authorization': 'Bearer $token', // Added Authorization header for delete request
          },
        );

        if (!mounted) return;

        if (response.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(response.body);
          if (data['status'] == 'success') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(data['message'])),
            );
            _fetchSessions();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${data['message']}')),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete session: ${response.statusCode}')),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting session: $e')),
        );
      }
    }
  }

  void _showAddAttendeeDialog(String sessionId) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return ManualAttendeeDialog(sessionId: sessionId, onAttendeeAdded: _fetchSessions);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Class Sessions'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70.0),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search sessions...',
                  prefixIcon: Icon(Icons.search, color: Theme.of(context).primaryColor),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: Colors.grey[600]),
                          onPressed: () {
                            _searchController.clear();
                            _filterSessions();
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
              ? Center(child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)))
              : _filteredSessions.isEmpty && _searchController.text.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.event_note, size: 80, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'No sessions found.',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.grey[700]),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Create one from the home page to get started.',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.add, color: Colors.white),
                            label: const Text('Create New Session', style: TextStyle(color: Colors.white)),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    )
                  : _filteredSessions.isEmpty && _searchController.text.isNotEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off, size: 80, color: Colors.grey[400]),
                              const SizedBox(height: 16),
                              Text(
                                'No matching sessions found.',
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.grey[700]),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Try adjusting your search terms.',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16.0),
                          itemCount: _filteredSessions.length,
                          itemBuilder: (context, index) {
                            final session = _filteredSessions[index];
                            String formattedTime;
                            try {
                              final startTime = DateTime.parse(session['start_time']);
                              formattedTime = DateFormat('MMMM d, yyyy - hh:mm a').format(startTime.toLocal());
                            } catch (e) {
                              print('Date parsing error: $e for time: ${session['start_time']}');
                              formattedTime = 'Invalid Date/Time';
                            }

                            return Card(
                              margin: const EdgeInsets.only(bottom: 16.0),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => AttendanceLogPage(sessionId: session['_id']),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${session['course_name'] ?? 'N/A'} (Course #: ${session['course_number'] ?? 'N/A'})',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Lecture #: ${session['lecture_sequence_number'] ?? 'N/A'}',
                                        style: Theme.of(context).textTheme.bodyMedium,
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'Lecturer: ${session['lecturer_name'] ?? 'N/A'}',
                                              style: Theme.of(context).textTheme.bodySmall,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            'Started: $formattedTime',
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                      const Divider(height: 24),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            icon: Icon(Icons.person_add, color: Theme.of(context).colorScheme.secondary),
                                            label: Text('Add Attendee', style: TextStyle(color: Theme.of(context).colorScheme.secondary)),
                                            onPressed: () => _showAddAttendeeDialog(session['_id']),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton.icon(
                                            icon: const Icon(Icons.delete, color: Colors.red),
                                            label: const Text('Delete', style: TextStyle(color: Colors.red)),
                                            onPressed: () => _deleteSession(session['_id']),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pop(context),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.arrow_back),
        label: const Text('New Session'),
        tooltip: 'Back to create session',
      ),
    );
  }
}