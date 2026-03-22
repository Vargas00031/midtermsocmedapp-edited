import 'dart:io';                                      // [IMPORT] File handling
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';                  // [IMPORT] Flutter UI framework
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';        // [IMPORT] Image picker from gallery
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';                 // [IMPORT] State management
import 'package:firebase_storage/firebase_storage.dart';  // [IMPORT] Firebase Storage
import '../models/post.dart';                            // [IMPORT] Post data model
import '../providers/post_provider.dart';                // [IMPORT] Post data provider
import '../providers/user_provider.dart';                // [IMPORT] User authentication provider
import '../theme/app_theme.dart';
import '../widgets/location_picker.dart';
import '../services/firebase_service.dart';             // [IMPORT] Firebase services

/// [CLASS] CreateMemoryScreen
/// [PURPOSE] StatefulWidget for creating new memory posts
/// [FUNCTIONALITY] Allows users to create posts with privacy settings and location
class CreateMemoryScreen extends StatefulWidget {
  const CreateMemoryScreen({super.key});

  @override
  State<CreateMemoryScreen> createState() => _CreateMemoryScreenState();
}

/// [CLASS] _CreateMemoryScreenState
/// [PURPOSE] State management for CreateMemoryScreen
/// [FUNCTIONALITY] Handles form input, location, image, and privacy settings
class _CreateMemoryScreenState extends State<CreateMemoryScreen> {
  
  // [FIELDS] Form controllers and validation
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  
  // [FIELDS] Location and media
  LatLng? _selectedLocation;                         // [FIELD] Selected GPS coordinates
  String _selectedAddress = 'No location selected';    // [FIELD] Human readable address
  String? _imageUrl;                                 // [FIELD] Selected image path/URL
  bool _isLoading = false;                            // [FIELD] Loading state
  
  // [FIELDS] Privacy and sharing
  PostPrivacy _privacy = PostPrivacy.public;            // [FIELD] Post privacy setting
  List<String> _sharedWith = [];                      // [FIELD] Users to share with

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    await userProvider.loadUserData();
    await _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _selectedLocation = LatLng(position.latitude, position.longitude);
      await _getAddress(_selectedLocation!);
      setState(() {});
    } catch (e) {
      debugPrint('Location error: $e');
    }
  }

  Future<void> _getAddress(LatLng position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks[0];
        _selectedAddress =
        "${place.locality}, ${place.administrativeArea}, ${place.country}";
        setState(() {});
      }
    } catch (e) {
      debugPrint('Address error: $e');
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (image != null) {
      setState(() => _isLoading = true);
      
      try {
        // Upload to Firebase Storage
        final firebaseService = FirebaseService.instance;
        final storageRef = firebaseService.storage
            .ref()
            .child('post_images')
            .child('${DateTime.now().millisecondsSinceEpoch}_${image.name}');
        
        final uploadTask = await storageRef.putFile(File(image.path));
        final downloadUrl = await uploadTask.ref.getDownloadURL();
        
        setState(() {
          _imageUrl = downloadUrl;  // Store the URL instead of file path
          _isLoading = false;
        });
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to upload image: $e')),
          );
        }
      }
    }
  }

  Future<void> _selectLocation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationPicker(),
      ),
    );

    if (result != null && result is LocationResult) {
      setState(() {
        _selectedLocation = result.location;
        _selectedAddress = result.address;
      });
    }
  }

  /// [FUNCTION] _createMemory
  /// [PARAMS] None (uses form controllers and state)
  /// [RETURNS] Future<void>
  /// [PURPOSE] Create new memory post with privacy settings
  /// [STEP 1] Validate form and location
  /// [STEP 2] Set loading state
  /// [STEP 3] Create post with privacy options
  /// [STEP 4] Navigate back on success
  Future<void> _createMemory() async {
    if (!_formKey.currentState!.validate()) return;    // [VALIDATE] Check form fields
    if (_selectedLocation == null) return;              // [VALIDATE] Check location selected

    setState(() => _isLoading = true);                // [STEP 2] Show loading

    try {
      final postProvider = Provider.of<PostProvider>(context, listen: false);
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // [STEP 3] Create post with privacy and sharing options
      await postProvider.createPost(
        userId: userProvider.userId,
        username: userProvider.userName,
        userProfileImage: userProvider.userProfileImage,
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        imageUrl: _imageUrl,
        latitude: _selectedLocation!.latitude,
        longitude: _selectedLocation!.longitude,
        privacy: _privacy,                           // [FIELD] Post privacy setting
        sharedWith: _sharedWith,                      // [FIELD] Users to share with
      );

      await postProvider.loadPosts();

      Navigator.pop(context);                           // [STEP 4] Go back to map
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Memory Created!')),
      );
    } catch (e) {
      debugPrint(e.toString());                         // [ERROR] Log creation error
    }

    setState(() => _isLoading = false);               // Hide loading
  }

  /// [FUNCTION] _getPrivacyLabel
  /// [PARAMS] privacy - PostPrivacy enum value
  /// [RETURNS] String - Human readable privacy label
  /// [PURPOSE] Convert privacy enum to display text
  String _getPrivacyLabel(PostPrivacy privacy) {
    switch (privacy) {
      case PostPrivacy.public:
        return 'Public - Anyone can see';
      case PostPrivacy.friends:
        return 'Friends - Only friends can see';
      case PostPrivacy.private:
        return 'Private - Only I can see';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Memory'),
        backgroundColor: AppTheme.primaryGreen,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // IMAGE
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey[200],
                  ),
                  child: _imageUrl != null
                      ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                        _imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[200],
                            child: const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                                  SizedBox(height: 8),
                                  Text('Image failed to load', style: TextStyle(color: Colors.grey)),
                                ],
                              ),
                            ),
                          );
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: Colors.grey[100],
                            child: const Center(
                              child: CircularProgressIndicator(color: Color(0xFF66BB6A)),
                            ),
                          );
                        },
                      ),
                      )
                      : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo, size: 50),
                      Text("Add Photo"),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // TITLE
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Memory Title',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                v == null || v.isEmpty ? 'Enter title' : null,
              ),

              const SizedBox(height: 16),

              // CONTENT
              TextFormField(
                controller: _contentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Memory Details',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                v == null || v.isEmpty ? 'Enter details' : null,
              ),

              const SizedBox(height: 16),

              // [UI] PRIVACY SETTINGS SECTION
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primaryGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Privacy Settings',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryGreen, // Replace hardcoded color
                      ),
                    ),
                    const SizedBox(height: 8),
                    
                    // [UI] Privacy dropdown
                    DropdownButtonFormField<PostPrivacy>(
                      value: _privacy,
                      decoration: const InputDecoration(
                        labelText: 'Who can see this memory?',
                        border: OutlineInputBorder(),
                      ),
                      items: PostPrivacy.values.map((PostPrivacy privacy) {
                        return DropdownMenuItem<PostPrivacy>(
                          value: privacy,
                          child: Text(_getPrivacyLabel(privacy)),
                        );
                      }).toList(),
                      onChanged: (PostPrivacy? value) {
                        setState(() {
                          _privacy = value ?? PostPrivacy.public;
                        });
                      },
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // [UI] Share with specific friends (for 'friends' privacy)
                    if (_privacy == PostPrivacy.friends) ...[
                      const Text(
                        'Share with specific friends (optional):',
                        style: TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 60,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!), // Replace hardcoded color
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const TextField(
                          decoration: InputDecoration(
                            hintText: 'Enter usernames separated by commas',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.all(12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // LOCATION
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primaryGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_selectedAddress)),
                    TextButton(
                      onPressed: _selectLocation,
                      child: const Text("Change"),
                    )
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // BUTTON
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _createMemory,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Create Memory"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}