import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;

/// Location picker result model
class LocationResult {
  final LatLng location;
  final String address;

  LocationResult({required this.location, required this.address});
}

/// Location picker widget using OpenStreetMap with accurate address display
class LocationPicker extends StatefulWidget {
  final LatLng? initialLocation;

  const LocationPicker({
    super.key,
    this.initialLocation,
  });

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final MapController _mapController = MapController();
  LatLng? _selectedLocation;
  List<Marker> _markers = [];
  bool _isLoading = false;
  String _selectedAddress = 'Selecting address...';

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
    if (_selectedLocation != null) {
      _addMarker(_selectedLocation!);
      _getAddress(_selectedLocation!);
    } else {
      _getCurrentLocation();
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
        );
        
        final currentLocation = LatLng(position.latitude, position.longitude);
        setState(() {
          _selectedLocation = currentLocation;
          _addMarker(currentLocation);
        });

        await _getAddress(currentLocation);
        _mapController.move(currentLocation, 15.0);
      }
    } catch (e) {
      debugPrint('Error getting current location: $e');
      final defaultLocation = const LatLng(37.7749, -122.4194);
      if (_selectedLocation == null) {
        setState(() {
          _selectedLocation = defaultLocation;
          _addMarker(defaultLocation);
        });
        await _getAddress(defaultLocation);
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _getAddress(LatLng position) async {
    setState(() {
      _selectedAddress = 'Getting address...';
    });

    // Try native geocoding first
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude, 
        position.longitude,
      );
      
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        
        final String name = place.name ?? '';
        final String subThoroughfare = place.subThoroughfare ?? '';
        final String thoroughfare = place.thoroughfare ?? '';
        final String subLocality = place.subLocality ?? '';
        final String locality = place.locality ?? '';
        final String administrativeArea = place.administrativeArea ?? '';
        final String postalCode = place.postalCode ?? '';
        final String country = place.country ?? '';

        List<String> addressParts = [];
        
        String streetAddress = '';
        if (subThoroughfare.isNotEmpty && thoroughfare.isNotEmpty) {
          streetAddress = '$subThoroughfare $thoroughfare';
        } else if (thoroughfare.isNotEmpty) {
          streetAddress = thoroughfare;
        } else if (name.isNotEmpty && !name.contains('+')) {
          streetAddress = name;
        }
        
        if (streetAddress.isNotEmpty) addressParts.add(streetAddress);
        if (subLocality.isNotEmpty) addressParts.add(subLocality);
        if (locality.isNotEmpty) addressParts.add(locality);
        if (administrativeArea.isNotEmpty) addressParts.add(administrativeArea);
        if (postalCode.isNotEmpty) addressParts.add(postalCode);
        if (country.isNotEmpty) addressParts.add(country);
        
        String address = addressParts.join(', ');
        if (address.isNotEmpty) {
          setState(() {
            _selectedAddress = address;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Native geocoding failed: $e');
    }

    // Fallback to Nominatim (OpenStreetMap)
    try {
      final response = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1'),
        headers: {'User-Agent': 'SocialMemoriesApp/1.0'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? displayName = data['display_name'];
        if (displayName != null && displayName.isNotEmpty) {
          setState(() {
            _selectedAddress = displayName;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Nominatim fallback failed: $e');
    }

    setState(() {
      _selectedAddress = 'Location: ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
    });
  }

  void _addMarker(LatLng position) {
    setState(() {
      _markers = [
        Marker(
          point: position,
          width: 50,
          height: 50,
          child: const Icon(
            Icons.location_on,
            color: Color(0xFF66BB6A),
            size: 40,
          ),
        ),
      ];
    });
  }

  void _selectLocation(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _addMarker(position);
    });
    _getAddress(position);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Location'),
        backgroundColor: const Color(0xFF66BB6A),
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation ?? const LatLng(37.7749, -122.4194),
              initialZoom: 15.0,
              onTap: (tapPosition, point) => _selectLocation(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.social_memories',
              ),
              MarkerLayer(
                markers: _markers,
              ),
            ],
          ),
          if (_isLoading)
            const Center(child: CircularProgressIndicator(color: Color(0xFF66BB6A))),
          
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Selected Address:',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedAddress,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _selectedLocation == null || _selectedAddress == 'Getting address...' ? null : () {
                          Navigator.pop(
                            context, 
                            LocationResult(location: _selectedLocation!, address: _selectedAddress)
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF66BB6A),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Confirm Location'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: FloatingActionButton(
              mini: true,
              onPressed: _getCurrentLocation,
              backgroundColor: Colors.white,
              child: const Icon(Icons.my_location, color: Color(0xFF66BB6A)),
            ),
          ),
        ],
      ),
    );
  }
}
