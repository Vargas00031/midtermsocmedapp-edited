import 'dart:io';                                      // [IMPORT] File handling for local image files
import 'package:flutter/material.dart';                // [IMPORT] Flutter UI framework
import 'package:image_picker/image_picker.dart';      // [IMPORT] Image picker from gallery/camera
import 'package:provider/provider.dart';              // [IMPORT] State management provider access
import '../providers/post_provider.dart';             // [IMPORT] Post data provider for user's memories
import '../providers/user_provider.dart';            // [IMPORT] User state management provider
import '../widgets/post_card.dart';                  // [IMPORT] Widget for displaying memory posts
// import '../widgets/user_card.dart';                  // [IMPORT] Widget for displaying user cards - commented out
import 'simple_login_screen.dart';                  // [IMPORT] Login screen for logout navigation
import 'map_screen.dart';                           // [IMPORT] Map screen navigation after profile setup
import 'followers_screen.dart';                      // [IMPORT] Followers/Following screen
// import 'friends_screen.dart';                       // [IMPORT] Friends screen navigation - commented out
/// [CLASS] ProfileScreen
/// [PURPOSE] StatefulWidget displaying user profile with memories and profile management
/// [FUNCTIONALITY] Shows user info, profile image, bio, stats, and user's memory posts
/// [NAVIGATION] First screen after login for profile setup, has button to go to Map
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});                   // [CONSTRUCTOR] Creates profile screen

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();  // [METHOD] Creates state instance
}

/// [CLASS] _ProfileScreenState
/// [PURPOSE] State management for ProfileScreen
/// [FUNCTIONALITY] Loads user data, manages bio editing, handles profile image upload
class _ProfileScreenState extends State<ProfileScreen> {
  
  // [FIELD] _bioController - TextEditingController for bio input field
  final TextEditingController _bioController = TextEditingController();
  
  // [FIELD] _isEditingBio - Boolean flag for bio editing mode (true = editing, false = viewing)
  bool _isEditingBio = false;

  /// [FUNCTION] initState
  /// [PARAMS] None
  /// [RETURNS] void
  /// [PURPOSE] Initialize widget state, load user data and memories after first frame
  /// [STEP 1] Call parent initState
  /// [STEP 2] Schedule post-frame callback to load data
  /// [STEP 3] Load user data from UserProvider
  /// [STEP 4] Set bio text if user has existing bio
  /// [STEP 5] Load user's memory posts
  @override
  void initState() {
    super.initState();                                  // [STEP 1] Initialize parent state
    
    // [STEP 2] Schedule data loading after first frame builds
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {                                    // [CHECK] Ensure widget still exists
        // [STEP 3] Load user data from UserProvider (Firebase + SharedPreferences)
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        await userProvider.loadUserData();
        
        // [STEP 4] Set bio text if user has existing bio
        if (userProvider.currentUser?.bio != null) {
          _bioController.text = userProvider.currentUser!.bio!;
        }
        
        // [STEP 5] Load user's memory posts from PostProvider
        _loadUserMemories();
      }
    });
  }

  /// [FUNCTION] dispose
  /// [PARAMS] None
  /// [RETURNS] void
  /// [PURPOSE] Clean up controllers when widget is destroyed
  @override
  void dispose() {
    _bioController.dispose();                           // [CLEANUP] Dispose bio text controller
    super.dispose();                                    // [CLEANUP] Call parent dispose
  }

  /// [FUNCTION] _loadUserMemories
  /// [PARAMS] None
  /// [RETURNS] Future<void>
  /// [PURPOSE] Load current user's memory posts from PostProvider
  /// [STEP 1] Get UserProvider to get current user ID
  /// [STEP 2] Get PostProvider to load posts
  /// [STEP 3] Call loadUserPosts with user ID
  Future<void> _loadUserMemories() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);  // [STEP 1] Get user provider
    final postProvider = Provider.of<PostProvider>(context, listen: false); // [STEP 2] Get post provider
    await postProvider.loadUserPosts(userProvider.userId);                    // [STEP 3] Load posts for this user
  }

  /// [FUNCTION] _pickAndUploadImage
  /// [PARAMS] None
  /// [RETURNS] Future<void>
  /// [PURPOSE] Pick image from gallery and upload to Firebase Storage
  /// [STEP 1] Use ImagePicker to select from gallery
  /// [STEP 2] Upload selected image to UserProvider
  /// [STEP 3] Show feedback and update UI if successful
  Future<void> _pickAndUploadImage() async {
    try {
      final ImagePicker picker = ImagePicker();              // [STEP 1] Create picker instance
      final XFile? image = await picker.pickImage(            // [ACTION] Pick from gallery
        source: ImageSource.gallery,
        imageQuality: 70,                                 // [STYLE] 70% quality for smaller file
      );
      
      // [STEP 3] Upload if image selected and widget mounted
      if (image != null && mounted) {
        // Show loading feedback
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Uploading profile image...'),
            backgroundColor: Color(0xFF66BB6A),
            duration: Duration(seconds: 2),
          ),
        );
        
        await Provider.of<UserProvider>(context, listen: false)
            .uploadProfileImage(File(image.path));        // [ACTION] Upload selected image
        
        // Show success feedback
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile image updated!'),
              backgroundColor: Color(0xFF66BB6A),
            ),
          );
        }
      }
    } catch (e) {
      // Show error feedback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile image: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// [FUNCTION] _saveBio
  /// [PARAMS] None (uses _bioController.text)
  /// [RETURNS] Future<void>
  /// [PURPOSE] Save user's bio text to UserProvider
  /// [STEP 1] Update bio in UserProvider
  /// [STEP 2] Exit editing mode if mounted
  Future<void> _saveBio() async {
    await Provider.of<UserProvider>(context, listen: false)
        .updateBio(_bioController.text.trim());       // [STEP 1] Save trimmed bio text
    if (mounted) {
      setState(() => _isEditingBio = false);          // [STEP 2] Exit editing mode
    }
  }

  /// [FUNCTION] build
  /// [PARAMS] context - BuildContext for widget tree
  /// [RETURNS] Widget - The profile screen UI
  /// [PURPOSE] Build the visual interface for user profile management
  @override
  Widget build(BuildContext context) {
    // [GET] Access UserProvider for user data
    final userProvider = Provider.of<UserProvider>(context);
    // [GET] Access PostProvider for user's memories
    final postProvider = Provider.of<PostProvider>(context);
    // [GET] Get current user model (null if not logged in)
    final user = userProvider.currentUser;

    return Scaffold(
      // [UI] App bar with profile title
      appBar: AppBar(
        title: const Text(
          'My Profile',
          style: TextStyle(
            color: Color(0xFF2E7D32),                  // [STYLE] Dark green text
            fontWeight: FontWeight.bold,               // [STYLE] Bold title
          ),
        ),
        backgroundColor: Colors.transparent,          // [STYLE] Transparent background
        elevation: 0,                                   // [STYLE] No shadow
        centerTitle: true,                            // [STYLE] Center title
        actions: [
          // [UI BUTTON] Logout button in app bar
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),  // [UI] Red logout icon
            onPressed: () async {                        // [ACTION] Logout user
              await userProvider.logout();              // [STEP 1] Call logout method
              if (mounted) {                            // [CHECK] Ensure widget exists
                // [STEP 2] Navigate to login and clear all routes
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (context) => const SimpleLoginScreen(),  // [NAVIGATE] Go to login
                  ),
                  (route) => false,                      // [CLEAR] Remove all previous routes
                );
              }
            },
          ),
        ],
      ),
      
      // [UI FAB] Always navigate to MapScreen
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(builder: (_) => const MapScreen()),
          );
        },
        backgroundColor: const Color(0xFF66BB6A),    // [STYLE] Green button
        icon: const Icon(Icons.map, color: Colors.white),  // [UI] Map icon
        label: const Text(                           // [UI] Button label
          'Go to Map',
          style: TextStyle(color: Colors.white),     // [STYLE] White text
        ),
      ),
      
      // [UI BODY] Main content with pull-to-refresh
      body: RefreshIndicator(
        onRefresh: _loadUserMemories,                 // [ACTION] Reload memories on pull
        color: const Color(0xFF66BB6A),            // [STYLE] Green refresh indicator
        child: SingleChildScrollView(               // [UI] Scrollable content
          padding: const EdgeInsets.all(16),       // [STYLE] 16px padding
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,  // [STYLE] Center align children
            children: [
              
              // [UI SECTION] Profile Header with image and camera button
              Stack(
                children: [
                  // [UI] Main profile avatar
                  CircleAvatar(
                    radius: 60,                       // [STYLE] 60px radius (120px diameter)
                    backgroundColor: const Color(0xFFE8F5E9),  // [STYLE] Light green bg
                    backgroundImage: (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty)
                        ? (user.profileImageUrl!.startsWith('http')   // [CHECK] Network or local?
                            ? NetworkImage(user.profileImageUrl!)     // [IMAGE] Load from network URL
                            : FileImage(File(user.profileImageUrl!)) as ImageProvider)  // [IMAGE] Load from local file
                        : null,                          // [IMAGE] No image = show icon
                    child: (user?.profileImageUrl == null || user!.profileImageUrl!.isEmpty)
                        ? const Icon(Icons.person, size: 60, color: Color(0xFF66BB6A))  // [UI] Default person icon
                        : null,
                  ),
                  
                  // [UI BUTTON] Camera button to change profile image
                  Positioned(
                    bottom: 0,                        // [STYLE] Bottom right position
                    right: 0,
                    child: CircleAvatar(
                      backgroundColor: const Color(0xFF66BB6A),  // [STYLE] Green background
                      radius: 18,                       // [STYLE] Small circle (36px diameter)
                      child: IconButton(
                        icon: const Icon(Icons.camera_alt, size: 18, color: Colors.white),  // [UI] Camera icon
                        onPressed: _pickAndUploadImage,  // [ACTION] Pick new image
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),             // [UI] Spacing
              
              // [UI] Username display
              Text(
                user?.username ?? 'Loading...',       // [FIELD] Show username or loading
                style: const TextStyle(
                  fontSize: 24,                       // [STYLE] Username font size
                  fontWeight: FontWeight.bold,      // [STYLE] Bold text
                  color: Color(0xFF2E7D32),         // [STYLE] Dark green
                ),
              ),
              const SizedBox(height: 8),               // [UI] Spacing
              
              // [UI SECTION] Bio Section - Editable or Display
              if (_isEditingBio)                     // [CONDITION] Show editing UI
                Column(
                  children: [
                    TextField(
                      controller: _bioController,     // [FIELD] Bio text controller
                      decoration: const InputDecoration(
                        hintText: 'Tell us about yourself...',  // [UI] Hint text
                      ),
                      maxLines: 2,                    // [STYLE] Multi-line input
                    ),
                    TextButton(
                      onPressed: _saveBio,            // [ACTION] Save bio
                      child: const Text('Save Bio'),
                    ),
                  ],
                )
              else                                  // [CONDITION] Show display UI
                GestureDetector(
                  onTap: () => setState(() => _isEditingBio = true),  // [ACTION] Tap to edit
                  child: Text(
                    (user?.bio != null && user!.bio!.isNotEmpty) 
                        ? user.bio!                  // [FIELD] Show existing bio
                        : 'Tap to add a bio',        // [UI] Prompt to add bio
                    textAlign: TextAlign.center,     // [STYLE] Center text
                    style: TextStyle(
                      color: Colors.grey[600],       // [STYLE] Grey text
                      fontStyle: FontStyle.italic,   // [STYLE] Italic style
                    ),
                  ),
                ),
              
              const SizedBox(height: 24),

              // Account discoverability (Firestore: accountVisibility)
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFC8E6C9)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Account privacy',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.accountPublic ?? true
                            ? 'Public — others can find you in Search Users (username or email).'
                            : 'Private — your profile is hidden from Search Users.',
                        style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Public'),
                            icon: Icon(Icons.public, size: 18),
                          ),
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Private'),
                            icon: Icon(Icons.lock_outline, size: 18),
                          ),
                        ],
                        selected: {user?.accountPublic ?? true},
                        onSelectionChanged: (Set<bool> next) async {
                          if (user == null) return;
                          final v = next.first;
                          await userProvider.updateAccountPrivacy(accountPublic: v);
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // [UI SECTION] Stats Row - Memories, Followers, Following
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,  // [STYLE] Even spacing
                children: [
                  _buildStat('Memories', postProvider.posts.length),  // [STAT] Post count
                  _buildStat('Followers', user?.followersCount ?? 0,  // [STAT] Follower count
                    onTap: () => _showFollowers(user?.uid ?? ''),     // [ACTION] Show followers list
                  ),
                  _buildStat('Following', user?.followingCount ?? 0,  // [STAT] Following count
                    onTap: () => _showFollowing(user?.uid ?? ''),    // [ACTION] Show following list
                  ),
                ],
              ),
              
              const Divider(height: 48),             // [UI] Divider line

              // [UI SECTION] Memories List Header
              const Align(
                alignment: Alignment.centerLeft,     // [STYLE] Left align
                child: Text(
                  'My Memories',
                  style: TextStyle(
                    fontSize: 20,                   // [STYLE] Header font size
                    fontWeight: FontWeight.bold,    // [STYLE] Bold text
                  ),
                ),
              ),
              const SizedBox(height: 16),             // [UI] Spacing
              
              // [UI CONDITIONAL] Show loading, empty, or list of memories
              if (postProvider.isLoading)           // [CHECK] Loading state
                const CircularProgressIndicator()    // [UI] Loading spinner
              else if (postProvider.posts.isEmpty)    // [CHECK] Empty state
                const Text('No memories yet. Start pinning!')  // [UI] Empty message
              else                                  // [CHECK] Has posts
                ListView.builder(
                  shrinkWrap: true,                  // [STYLE] Take only needed space
                  physics: const NeverScrollableScrollPhysics(),  // [STYLE] Disable nested scrolling
                  itemCount: postProvider.posts.length,  // [FIELD] Number of posts
                  itemBuilder: (context, index) => PostCard(
                    post: postProvider.posts[index],  // [FIELD] Post data for card
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Show followers list
  void _showFollowers(String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FollowersScreen(
          userId: userId,
          isFollowers: true,
        ),
      ),
    );
  }

  /// Show following list
  void _showFollowing(String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FollowersScreen(
          userId: userId,
          isFollowers: false,
        ),
      ),
    );
  }

  /// [FUNCTION] _buildStat
  /// [PARAMS] label - Stat name (e.g., 'Memories')
  /// [PARAMS] value - Numeric value to display
  /// [PARAMS] onTap - Optional callback for when stat is tapped
  /// [RETURNS] Widget - Column with value and label
  /// [PURPOSE] Build a statistic display widget
  Widget _buildStat(String label, int value, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            '$value',                                 // [FIELD] Numeric value
            style: TextStyle(
              fontSize: 20,                           // [STYLE] Value font size
              fontWeight: FontWeight.bold,           // [STYLE] Bold number
              color: onTap != null ? const Color(0xFF2E7D32) : null,  // [STYLE] Green if clickable
            ),
          ),
          Text(
            label,                                    // [FIELD] Stat name
            style: TextStyle(
              color: Colors.grey,                   // [STYLE] Grey label
              fontSize: onTap != null ? 13 : 12,     // [STYLE] Slightly larger if clickable
            ),
          ),
        ],
      ),
    );
  }
}
