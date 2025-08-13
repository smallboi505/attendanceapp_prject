import cv2
import os

# Function to create the directory if it doesn't exist
def create_known_faces_dir():
    if not os.path.exists("known_faces"):
        os.makedirs("known_faces")
        print("Created 'known_faces' directory.")

def capture_image(name):
    # Create the known_faces directory
    create_known_faces_dir()

    # Check if an image with this name already exists
    if os.path.exists(f"known_faces/{name}.jpg"):
        print(f"An image for '{name}' already exists. Skipping capture.")
        return

    # Open a connection to the first webcam (index 0)
    video_capture = cv2.VideoCapture(0)
    if not video_capture.isOpened():
        print("Error: Could not open webcam.")
        return

    print(f"Webcam is on. Press 's' to save the image for {name}.")
    print("Press 'q' to quit.")

    while True:
        # Capture frame-by-frame
        ret, frame = video_capture.read()
        if not ret:
            print("Error: Failed to capture image.")
            break

        # Display the resulting frame
        cv2.imshow('Capture Image', frame)

        # Wait for a key press
        key = cv2.waitKey(1) & 0xFF

        # If 's' is pressed, save the image
        if key == ord('s'):
            filename = f"known_faces/{name}.jpg"
            cv2.imwrite(filename, frame)
            print(f"Image saved as {filename}")
            break

        # If 'q' is pressed, quit
        elif key == ord('q'):
            print("Capture process quit.")
            break

    # Release the webcam connection
    video_capture.release()
    # Close all OpenCV windows
    cv2.destroyAllWindows()

if __name__ == "__main__":
    student_name = input("Enter the student's name (e.g., 'john_doe'): ")
    capture_image(student_name)