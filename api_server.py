import cv2
import os
import numpy as np
import base64
from deepface import DeepFace
from datetime import datetime, timedelta, timezone # Import timedelta and timezone
from pymongo import MongoClient
from bson.objectid import ObjectId # Import ObjectId for querying by ID
from flask import Flask, request, jsonify
from flask_cors import CORS
from flask_jwt_extended import create_access_token, get_jwt, get_jwt_identity, unset_jwt_cookies, jwt_required, JWTManager

# --- Flask App Initialization ---
app = Flask(__name__)
CORS(app)

# --- JWT Configuration ---
app.config["JWT_SECRET_KEY"] = "super-secret"  # Change this in production!
app.config["JWT_ACCESS_TOKEN_EXPIRES"] = timedelta(hours=1)
jwt = JWTManager(app)

# A simple hardcoded user for demonstration purposes
USERS = {
    "admin": "password123"
}

# --- Re-using your core functions ---
def get_known_face_paths():
    known_face_paths = []
    # Ensure 'known_faces' directory exists
    if not os.path.exists("known_faces"):
        os.makedirs("known_faces")
    for filename in os.listdir("known_faces"):
        if filename.endswith(".jpg") or filename.endswith(".jpeg"):
            known_face_paths.append(os.path.join("known_faces", filename))
    return known_face_paths

# --- MongoDB Connections ---
def get_mongo_client():
    mongo_uri = "mongodb://localhost:27017/"
    return MongoClient(mongo_uri)

def get_attendance_collection(client):
    db = client["attendance_system_db"]
    return db["attendance_log"]

def get_sessions_collection(client):
    db = client["attendance_system_db"]
    return db["class_sessions"]

# --- JWT Endpoints ---
@app.route("/token", methods=["POST"])
def create_token():
    """Endpoint for user login."""
    username = request.json.get("username", None)
    password = request.json.get("password", None)
    if username != "admin" or password != "password123":
        return jsonify({"message": "Invalid username or password"}), 401

    access_token = create_access_token(identity=username)
    return jsonify(access_token=access_token)
    
# --- New Function to Log a New Session ---
@app.route('/create_session', methods=['POST'])
@jwt_required() # Protect this endpoint
def create_session():
    data = request.get_json()
    try:
        if not data or not all(k in data for k in ['course_name', 'course_number', 'lecturer_name', 'lecture_sequence_number']):
            return jsonify({"status": "error", "message": "Missing required form data"}), 400
            
        client = get_mongo_client()
        sessions_collection = get_sessions_collection(client)
        
        # Check for duplicate session: same course number and lecture sequence number
        existing_session = sessions_collection.find_one({
            "course_number": data['course_number'],
            "lecture_sequence_number": data['lecture_sequence_number']
        })

        if existing_session:
            return jsonify({"status": "error", "message": "A session with this Course Number and Lecture Number already exists."}), 409
            
        session_document = {
            "course_name": data['course_name'],
            "course_number": data['course_number'],
            "lecturer_name": data['lecturer_name'],
            "lecture_sequence_number": data['lecture_sequence_number'],
            "start_time": datetime.now(timezone.utc).isoformat()
        }
        
        result = sessions_collection.insert_one(session_document)
        
        return jsonify({
            "status": "success",
            "message": "Session created successfully",
            "session_id": str(result.inserted_id)
        }), 200
    
    except Exception as e:
        # Generic error message
        print(f"Error in create_session: {e}")
        return jsonify({"status": "error", "message": "Failed to create session due to a server error."}), 500

# --- Function to Log Attendance with Session ID ---
def log_attendance_to_mongo(name, session_id, method="camera"):
    try:
        client = get_mongo_client()
        attendance_collection = get_attendance_collection(client)
        
        existing_attendance = attendance_collection.find_one({
            "session_id": ObjectId(session_id),
            "name": name,
            "date": datetime.now(timezone.utc).strftime("%Y-%m-%d")
        })

        if existing_attendance:
            print(f"Attendance for {name} in session {session_id} on {datetime.now(timezone.utc).strftime('%Y-%m-%d')} already exists. Skipping.")
            return False
            
        attendance_document = {
            "session_id": ObjectId(session_id),
            "name": name,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "date": datetime.now(timezone.utc).strftime("%Y-%m-%d"),
            "method": method
        }
        
        result = attendance_collection.insert_one(attendance_document)
        print(f"Attendance logged for {name} to session {session_id} with ID: {result.inserted_id}")
        return True
    except Exception as e:
        print(f"Failed to log attendance to MongoDB: {e}")
        return False

# --- Core Recognition Logic (Updated to accept a session_id) ---
@app.route('/check_attendance', methods=['POST'])
def check_attendance():
    data = request.get_json()
    if 'image' not in data or 'session_id' not in data:
        return jsonify({"status": "error", "message": "Missing image or session_id data"}), 400

    image_data_b64 = data['image']
    session_id = data['session_id']
    
    try:
        image_bytes = base64.b64decode(image_data_b64)
        np_arr = np.frombuffer(image_bytes, np.uint8)
        frame = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)

        if frame is None:
            return jsonify({"status": "error", "message": "Could not decode image"}), 400

        known_face_paths = get_known_face_paths()
        
        if not known_face_paths:
            return jsonify({"status": "fail", "message": "No known faces registered. Please add faces first."}), 404

        matches = DeepFace.find(
            img_path=frame, 
            db_path="known_faces", 
            enforce_detection=True, 
            model_name="Facenet",
            detector_backend="opencv",
            distance_metric="cosine"
        )
        
        if isinstance(matches, list) and len(matches) > 0 and not matches[0].empty and 'identity' in matches[0].columns:
            match_df = matches[0].sort_values(by='distance').reset_index(drop=True)
            
            best_match_path = match_df['identity'][0]
            matched_name_raw = os.path.basename(os.path.splitext(best_match_path)[0])
            matched_name = matched_name_raw.replace('_', ' ').title()
            distance = match_df['distance'][0]
            
            if log_attendance_to_mongo(matched_name, session_id, method="camera"):
                return jsonify({"status": "success", "name": matched_name, "distance": distance})
            else:
                return jsonify({"status": "fail", "message": f"Attendance for {matched_name} already recorded for this session."})
        else:
            return jsonify({"status": "fail", "message": "No recognized face found or no face detected in the image."})
            
    except Exception as e:
        # Generic error message
        print(f"Server error during check_attendance: {e}")
        return jsonify({"status": "error", "message": "An unexpected server error occurred during attendance check."}), 500

# --- New Route to get all class sessions ---
@app.route('/sessions', methods=['GET'])
@jwt_required() # Protect this endpoint
def get_sessions():
    try:
        client = get_mongo_client()
        sessions_collection = get_sessions_collection(client)
        sessions = list(sessions_collection.find({}, {
            '_id': 1, 
            'course_name': 1, 
            'course_number': 1,
            'lecturer_name': 1, 
            'lecture_sequence_number': 1,
            'start_time': 1
        }))
        
        for session in sessions:
            session['_id'] = str(session['_id'])
            if 'start_time' in session and isinstance(session['start_time'], datetime):
                session['start_time'] = session['start_time'].isoformat()
            elif 'start_time' not in session:
                 session['start_time'] = "N/A"
            session['course_name'] = session.get('course_name', 'N/A')
            session['course_number'] = session.get('course_number', 'N/A')
            session['lecturer_name'] = session.get('lecturer_name', 'N/A')
            session['lecture_sequence_number'] = session.get('lecture_sequence_number', 'N/A')

        return jsonify({"status": "success", "sessions": sessions})
    
    except Exception as e:
        # Generic error message
        print(f"Error fetching sessions: {e}")
        return jsonify({"status": "error", "message": "Failed to retrieve sessions due to a server error."}), 500

# --- New Route to get attendance for a specific session ---
@app.route('/attendance_list/<session_id>', methods=['GET'])
@jwt_required() # Protect this endpoint
def get_attendance_list(session_id):
    try:
        client = get_mongo_client()
        attendance_collection = get_attendance_collection(client)
        
        attendance_list_cursor = attendance_collection.find({"session_id": ObjectId(session_id)}, {'_id': 0})
        attendance_list = []
        for record in attendance_list_cursor:
            if 'session_id' in record and isinstance(record['session_id'], ObjectId):
                record['session_id'] = str(record['session_id'])
            
            record['timestamp'] = record.get('timestamp')
            if record['timestamp'] and isinstance(record['timestamp'], datetime):
                record['timestamp'] = record['timestamp'].isoformat()
            elif record['timestamp'] and not isinstance(record['timestamp'], str):
                 record['timestamp'] = "Invalid Time"
            record['name'] = record.get('name', 'N/A')
            record['method'] = record.get('method', 'unknown')

            attendance_list.append(record)


        return jsonify({"status": "success", "attendance": attendance_list})
    
    except Exception as e:
        # Generic error message
        print(f"Error fetching attendance list: {e}")
        return jsonify({"status": "error", "message": "Failed to fetch attendance records due to a server error."}), 500

# --- New Route to delete a session and its attendance logs ---
@app.route('/sessions/<session_id>', methods=['DELETE'])
@jwt_required() # Protect this endpoint
def delete_session(session_id):
    try:
        client = get_mongo_client()
        sessions_collection = get_sessions_collection(client)
        attendance_collection = get_attendance_collection(client)

        session_delete_result = sessions_collection.delete_one({"_id": ObjectId(session_id)})
        
        if session_delete_result.deleted_count == 0:
            return jsonify({"status": "error", "message": "Session not found."}), 404

        attendance_delete_result = attendance_collection.delete_many({"session_id": ObjectId(session_id)})
        
        return jsonify({
            "status": "success",
            "message": f"Session and {attendance_delete_result.deleted_count} attendance logs deleted successfully."
        })

    except Exception as e:
        # Generic error message
        print(f"Error deleting session: {e}")
        return jsonify({"status": "error", "message": "Failed to delete session due to a server error."}), 500

# --- FIX: New Route to manually add an attendee to a session ---
@app.route('/add_manual_attendance', methods=['POST'])
@jwt_required() # Protect this endpoint
def add_manual_attendance():
    data = request.get_json()
    if not data or 'name' not in data or 'session_id' not in data:
        return jsonify({"status": "error", "message": "Missing 'name' or 'session_id' in request data"}), 400

    student_name = data['name']
    session_id = data['session_id']
    
    if not student_name or len(student_name.strip()) == 0:
        return jsonify({"status": "error", "message": "Student name cannot be empty."}), 400

    try:
        if log_attendance_to_mongo(student_name, session_id, method="manual"):
            return jsonify({"status": "success", "message": f"Manually logged attendance for {student_name}."})
        else:
            return jsonify({"status": "fail", "message": f"Attendance for {student_name} already recorded for this session."})
    except Exception as e:
        # Generic error message
        print(f"Error manually adding attendee: {e}")
        return jsonify({"status": "error", "message": "Failed to manually add attendee due to a server error."}), 500

if __name__ == "__main__":
    print("Flask server starting...")
    print("Serving at http://127.0.0.1:5000")
    app.run(debug=True)