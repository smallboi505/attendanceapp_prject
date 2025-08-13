// lib/admin_page.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'session_list_page.dart';
import 'main.dart'; // Import main.dart to access the global cameras list

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _formKey = GlobalKey<FormState>();
  final _courseNameController = TextEditingController();
  final _courseNumberController = TextEditingController();
  final _lecturerNameController = TextEditingController();
  final _lectureNumberController = TextEditingController();
  String _statusMessage = '';
  
  @override
  void dispose() {
    _courseNameController.dispose();
    _courseNumberController.dispose();
    _lecturerNameController.dispose();
    _lectureNumberController.dispose();
    super.dispose();
  }
  
  Future<void> _logout() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  Future<void> _createSession() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _statusMessage = 'Creating session...';
      });
      final Uri url = Uri.parse('http://localhost:5000/create_session');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? token = prefs.getString('accessToken');

      try {
        final http.Response response = await http.post(
          url,
          headers: <String, String>{
            'Content-Type': 'application/json; charset=UTF-8',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(<String, String>{
            'course_name': _courseNameController.text,
            'course_number': _courseNumberController.text,
            'lecturer_name': _lecturerNameController.text,
            'lecture_sequence_number': _lectureNumberController.text,
          }),
        );
        if (!mounted) return;
        
        if (response.statusCode == 200) {
          final Map<String, dynamic> result = jsonDecode(response.body);
          if (result['status'] == 'success') {
            setState(() {
              _statusMessage = result['message'];
            });
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => CameraScreen(sessionId: result['session_id']),
              ),
            );
          } else {
            setState(() {
              _statusMessage = 'Error: ${result['message']}';
            });
          }
        } else if (response.statusCode == 401) {
          setState(() {
            _statusMessage = 'Authentication failed. Please log in again.';
          });
          _logout(); // Logout on authentication failure
        }
        else if (response.statusCode == 409) {
          final Map<String, dynamic> result = jsonDecode(response.body);
          setState(() {
            _statusMessage = 'Error: ${result['message']}';
          });
        }
        else {
          setState(() {
            _statusMessage = 'Server responded with error: ${response.statusCode}';
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Network Error: Failed to connect to server. ($e)';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create New Class Session'),
        actions: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.list, color: Colors.white),
              label: const Text('View Sessions', style: TextStyle(color: Colors.white)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SessionListPage()),
                );
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Start a New Session',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _courseNameController,
                        decoration: const InputDecoration(
                          labelText: 'Course Name',
                          hintText: 'e.g., Introduction to Programming',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a course name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _courseNumberController,
                        decoration: const InputDecoration(
                          labelText: 'Course Number',
                          hintText: 'e.g., CS101',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a course number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _lecturerNameController,
                        decoration: const InputDecoration(
                          labelText: 'Lecturer Name',
                          hintText: 'e.g., Prof. Jane Doe',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter the lecturer name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _lectureNumberController,
                        decoration: const InputDecoration(
                          labelText: 'Lecture Number',
                          hintText: 'e.g., 1, 2, 3...',
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a lecture number';
                          }
                          if (int.tryParse(value) == null) {
                            return 'Please enter a valid number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 32),
                      ElevatedButton(
                        onPressed: _createSession,
                        child: const Text('Start Attendance Session'),
                      ),
                      if (_statusMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Text(
                            _statusMessage,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: _statusMessage.contains('Error') ? Colors.red.shade700 : Theme.of(context).primaryColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CameraScreen extends StatefulWidget {
  final String sessionId;
  const CameraScreen({super.key, required this.sessionId});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  String _statusMessage = 'Press the button to check attendance.';
  bool _isCheckingAttendance = false;
  late final FaceDetector _faceDetector;
  bool _isFaceDetected = false;

  @override
  void initState() {
    super.initState();
    if (cameras.isEmpty) {
      _statusMessage = 'No cameras found. Please ensure a camera is available and permissions are granted.';
      _initializeControllerFuture = Future.value();
      return;
    }
    _controller = CameraController(
      cameras.first,
      ResolutionPreset.medium,
    );

    _initializeControllerFuture = _controller.initialize().then((_) {
      if (!mounted) {
        return;
      }
      if (!kIsWeb) {
        _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableLandmarks: false,
            enableContours: false,
          ),
        );
        _controller.startImageStream(_processCameraImage);
      }
      setState(() {});
    }).catchError((e) {
      if (!mounted) {
        return;
      }
      if (e is CameraException) {
        switch (e.code) {
          case 'CameraAccessDenied':
            setState(() { _statusMessage = 'Camera access denied. Please grant permissions.'; });
            break;
          default:
            setState(() { _statusMessage = 'Error initializing camera: ${e.description}'; });
            break;
        }
      } else {
        setState(() { _statusMessage = 'Unknown error initializing camera: $e'; });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    if (!kIsWeb) {
      _faceDetector.close();
    }
    super.dispose();
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (!mounted || _isCheckingAttendance) {
      return;
    }
    
    final InputImage? inputImage = _inputImageFromCameraImage(image);
    if (inputImage == null) return;
    
    try {
      final List<Face> faces = await _faceDetector.processImage(inputImage);
      if (!mounted) return;
      setState(() {
        _isFaceDetected = faces.isNotEmpty;
      });
    } catch (e) {
      print("Face detection error: $e");
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    if (cameras.isEmpty) return null;
    
    final camera = cameras.first;
    final sensorOrientation = camera.sensorOrientation;
    
    final rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null || (Platform.isAndroid && format != InputImageFormat.nv21) || (Platform.isIOS && format != InputImageFormat.bgra8888)) return null;

    final plane = image.planes.first;
    final InputImageMetadata metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: plane.bytesPerRow,
    );

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: metadata,
    );
  }

  Future<void> _checkAttendance() async {
    if (!kIsWeb && !_isFaceDetected) {
      setState(() {
        _statusMessage = 'No face detected! Please position yourself in front of the camera.';
      });
      return;
    }
    
    if (_isCheckingAttendance || cameras.isEmpty || !_controller.value.isInitialized) {
      return;
    }

    setState(() {
      _isCheckingAttendance = true;
      _statusMessage = 'Sending image to server...';
    });

    try {
      if (!kIsWeb && _controller.value.isStreamingImages) {
        await _controller.stopImageStream();
      }
      
      await _initializeControllerFuture;
      final XFile image = await _controller.takePicture();
      
      final Uri url = Uri.parse('http://localhost:5000/check_attendance');

      final http.Response response = await http.post(
        url,
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{
          'image': base64Encode(await image.readAsBytes()),
          'session_id': widget.sessionId,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> result = jsonDecode(response.body);
        if (result['status'] == 'success') {
          setState(() {
            _statusMessage = 'Attendance Logged for ${result['name']}!';
          });
        } else {
          setState(() {
            _statusMessage = result['message'];
          });
        }
      } else {
        setState(() {
          _statusMessage = 'Server responded with error: ${response.statusCode}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Failed to check attendance: $e';
      });
    } finally {
      setState(() {
        _isCheckingAttendance = false;
        if (!kIsWeb && _controller.value.isInitialized && !_controller.value.isStreamingImages) {
           _controller.startImageStream(_processCameraImage);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance System'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
          tooltip: 'Back to Home',
        ),
      ),
      body: Center(
        child: FutureBuilder<void>(
          future: _initializeControllerFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.done) {
              if (cameras.isEmpty || !_controller.value.isInitialized) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.videocam_off, size: 60, color: Colors.grey),
                      const SizedBox(height: 20),
                      Text(
                        _statusMessage.isEmpty ? 'Failed to initialize camera. Check permissions and device.' : _statusMessage,
                        style: const TextStyle(fontSize: 18),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  );
                }
                
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 300, // Reduced width
                      height: 400, // Reduced height
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CameraPreview(_controller),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (!kIsWeb)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: _isFaceDetected ? Colors.green.withOpacity(0.7) : Colors.red.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _isFaceDetected ? 'Face detected! You may check in.' : 'No face detected. Please adjust position.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _isCheckingAttendance ? null : _checkAttendance,
                      child: _isCheckingAttendance
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Check Attendance'),
                    ),
                    const SizedBox(height: 20),
                  ],
                );
            } else {
              return const CircularProgressIndicator();
            }
          },
        ),
      ),
    );
  }
}