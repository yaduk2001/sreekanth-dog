import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:convert';

class BreedSelectionPage extends StatefulWidget {
  const BreedSelectionPage({super.key});

  @override
  State<BreedSelectionPage> createState() => _BreedSelectionPageState();
}

class _BreedSelectionPageState extends State<BreedSelectionPage> {
  File? _imageFile;
  String? _breedResult;
  bool _isLoading = false;

  Future<void> _getImage(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: source);
      
      if (image != null) {
        setState(() {
          _imageFile = File(image.path);
          _breedResult = null;
          _isLoading = true;
        });
        
        await _detectBreed();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  Future<void> _detectBreed() async {
    try {
      // Replace with your Google Cloud Vision API key
      const apiKey = 'AIzaSyCPuFJeb9QsG2pbte67t5asRD62TMO904o';
      final url = Uri.parse(
        'https://vision.googleapis.com/v1/images:annotate?key=$apiKey',
      );

      // Encode image to base64
      final bytes = await _imageFile!.readAsBytes();
      final base64Image = base64Encode(bytes);

      final response = await http.post(
        url,
        body: jsonEncode({
          'requests': [{
            'image': {'content': base64Image},
            'features': [
              {'type': 'OBJECT_LOCALIZATION', 'maxResults': 5},
              {'type': 'LABEL_DETECTION', 'maxResults': 5},
              {'type': 'WEB_DETECTION', 'maxResults': 5},
            ],
          }],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final responses = data['responses'][0];
        
        // List of common dog breeds
        final List<String> dogBreeds = [
          'Labrador Retriever', 'German Shepherd', 'Golden Retriever',
          'French Bulldog', 'Bulldog', 'Poodle', 'Beagle', 'Rottweiler',
          'Dachshund', 'Yorkshire Terrier', 'Boxer', 'Pug', 'Siberian Husky',
          'Shih Tzu', 'Great Dane', 'Doberman', 'Chihuahua', 'Chow Chow',
          'Pomeranian', 'Border Collie', 'Corgi', 'Dalmatian', 'Pit Bull',
          'Australian Shepherd', 'Bernese Mountain Dog', 'Cocker Spaniel',
          // Add more breeds as needed
        ];

        // Check object localization results
        String? detectedBreed;
        if (responses.containsKey('localizedObjectAnnotations')) {
          final objects = responses['localizedObjectAnnotations'] as List;
          for (var obj in objects) {
            if (obj['name'].toString().toLowerCase() == 'dog') {
              // Found a dog, now look for breed-specific information
              if (responses.containsKey('webDetection')) {
                final webEntities = responses['webDetection']['webEntities'] as List;
                for (var entity in webEntities) {
                  final description = entity['description'].toString().toLowerCase();
                  for (var breed in dogBreeds) {
                    if (description.contains(breed.toLowerCase())) {
                      detectedBreed = breed;
                      break;
                    }
                  }
                  if (detectedBreed != null) break;
                }
              }
              break;
            }
          }
        }

        // If no breed found in object localization, check labels
        if (detectedBreed == null && responses.containsKey('labelAnnotations')) {
          final labels = responses['labelAnnotations'] as List;
          for (var label in labels) {
            final description = label['description'].toString();
            for (var breed in dogBreeds) {
              if (description.toLowerCase().contains(breed.toLowerCase())) {
                detectedBreed = breed;
                break;
              }
            }
            if (detectedBreed != null) break;
          }
        }

        setState(() {
          if (detectedBreed != null) {
            _breedResult = detectedBreed;
          } else {
            // Check if it's at least a dog
            final isADog = responses['labelAnnotations'].any((label) =>
                label['description'].toString().toLowerCase() == 'dog');
            _breedResult = isADog
                ? 'Dog detected but breed could not be identified'
                : 'No dog detected in the image';
          }
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to analyze image');
      }
    } catch (e) {
      setState(() {
        _breedResult = 'Error detecting breed';
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detect Dog Breed'),
        backgroundColor: Colors.brown,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_imageFile != null) ...[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    _imageFile!,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_breedResult != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Text(
                          'Detected Breed:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _breedResult!,
                          style: const TextStyle(fontSize: 20),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            _buildSelectionButton(
              context,
              icon: Icons.camera_alt,
              label: 'Take a Photo',
              onPressed: () => _getImage(ImageSource.camera),
            ),
            const SizedBox(height: 16),
            _buildSelectionButton(
              context,
              icon: Icons.photo_library,
              label: 'Choose from Gallery',
              onPressed: () => _getImage(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 32),
      label: Text(
        label,
        style: const TextStyle(fontSize: 18),
      ),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          vertical: 20,
          horizontal: 32,
        ),
      ),
    );
  }
} 