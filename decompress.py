import bz2
import os

def decompress_file(filename):
    # Create the path for the compressed and uncompressed files
    compressed_file_path = filename + '.bz2'
    decompressed_file_path = filename

    # Check if the compressed file exists
    if not os.path.exists(compressed_file_path):
        print(f"Error: {compressed_file_path} not found.")
        return

    print(f"Decompressing {compressed_file_path}...")
    try:
        with open(decompressed_file_path, 'wb') as new_file, bz2.open(compressed_file_path, 'rb') as file:
            for data in iter(lambda: file.read(100 * 1024), b''):
                new_file.write(data)
        print(f"Successfully decompressed to {decompressed_file_path}")

        # Clean up the compressed file
        os.remove(compressed_file_path)
        print(f"Deleted original compressed file: {compressed_file_path}")

    except Exception as e:
        print(f"An error occurred: {e}")

# Call the function for both files
decompress_file('dlib_face_recognition_resnet_model_v1.dat')
decompress_file('shape_predictor_5_face_landmarks.dat')

print("\nDecompression complete. Please try running attendance_system.py now.")