import cv2
import os
from deepface import DeepFace
from datetime import datetime
from pymongo import MongoClient

# --- Step 1: Prepare the known faces ---
def get_known_face_paths():
    known_face_paths = []
    known_face_names = []
    for filename in os.listdir("known_faces"):
        if filename.endswith(".jpg") or filename.endswith(".jpeg"):
            known_face_paths.append(os.path.join("known_faces", filename))
            name = os.path.splitext(filename)[0]
            known_face_names.append(name.replace('_', ' ').title())
    return known_face_paths, known_face_names

# --- Step 2: MongoDB Connection and Logging ---
def get_mongo_collection():
    # Use your MongoDB connection URI. 
    # For a local instance, this is the default.
    # If you have a different setup (username/password), change this line.
    mongo_uri = "mongodb://localhost:27017/"
    
    client = MongoClient(mongo_uri)
    
    # Select the database and collection
    db = client["attendance_system_db"]
    collection = db["attendance_log"]
    
    return collection

def log_attendance_to_mongo(name):
    try:
        attendance_collection = get_mongo_collection()
        
        # Create a document (Python dictionary) to insert
        attendance_document = {
            "name": name,
            "timestamp": datetime.now(),
            "date": datetime.now().strftime("%Y-%m-%d")
        }
        
        # Insert the document into the collection
        result = attendance_collection.insert_one(attendance_document)
        print(f"Attendance logged to MongoDB for {name} with ID: {result.inserted_id}")
        
    except Exception as e:
        print(f"Failed to log attendance to MongoDB: {e}")

# --- Step 3: Main Recognition Logic ---
def recognize_face():
    known_paths, known_names = get_known_face_paths()
    
    if not known_paths:
        print("No known faces found. Cannot proceed.")
        return

    video_capture = cv2.VideoCapture(0)
    
    print("Webcam is on. Press 'c' to capture and check for a match.")
    print("Press 'q' to quit.")

    while True:
        ret, frame = video_capture.read()
        
        cv2.imshow('Attendance System', frame)
        
        key = cv2.waitKey(1) & 0xFF
        
        if key == ord('c'):
            print("Checking for a match...")
            try:
                # DeepFace will detect the face and compare it to the known faces
                matches = DeepFace.find(img_path=frame, db_path="known_faces", enforce_detection=True, model_name="Facenet")

                if isinstance(matches, list) and len(matches) > 0 and 'identity' in matches[0].columns:
                    # Find the best match
                    match_df = matches[0].sort_values(by='distance').reset_index(drop=True)
                    best_match_path = match_df['identity'][0]
                    
                    matched_name = os.path.basename(os.path.splitext(best_match_path)[0]).replace('_', ' ').title()
                    distance = match_df['distance'][0]
                    
                    if distance < 0.4:
                        log_attendance_to_mongo(matched_name)
                    else:
                        print(f"No match found. Closest match was {matched_name} with distance {distance}.")
                        
                else:
                    print("No faces detected in the frame.")
                    
            except Exception as e:
                print(f"An error occurred during face detection: {e}")
                print("Please ensure a clear face is visible in the frame.")
            
            break
            
        if key == ord('q'):
            print("Quitting attendance system.")
            break

    video_capture.release()
    cv2.destroyAllWindows()

if __name__ == "__main__":
    recognize_face()