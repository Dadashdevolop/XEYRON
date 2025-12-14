import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:animate_do/animate_do.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

// --- MOUSE SÜRÜKLEME AYARI (WINDOWS İÇİN KRİTİK) ---
class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };
}

// --- TASARIM SABİTLERİ ---
const Color kBgColor = Color(0xFF121212);
const Color kCardColor = Color(0xFF1E1E2C);
const Color kAccentColor = Color(0xFF00E676);
const Color kAccentColor2 = Color(0xFF0EA5E9);
const Color kTextSecondary = Colors.white54;
const double kBorderRadius = 25.0;
const String kDefaultUserId = 'demo-user';
const LinearGradient kBgGradient = LinearGradient(
  colors: [Color(0xFF0B1221), Color(0xFF0F172A), Color(0xFF111827)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const LinearGradient kAccentGradient = LinearGradient(
  colors: [kAccentColor, kAccentColor2],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

class AppUser {
  final String id;
  final String username;
  final String email;

  const AppUser({required this.id, required this.username, required this.email});

  static const AppUser guest =
      AppUser(id: kDefaultUserId, username: 'Misafir', email: '');

  bool get isGuest => id == kDefaultUserId;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI Emlak',
      scrollBehavior: AppScrollBehavior(),
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.transparent,
        primaryColor: kAccentColor,
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: kAccentColor,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCardColor,
          hintStyle: const TextStyle(color: Colors.white38),
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: kAccentColor),
            borderRadius: BorderRadius.circular(15),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
            borderRadius: BorderRadius.circular(15),
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        ),
        textTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).textTheme,
        ).apply(bodyColor: Colors.white, displayColor: Colors.white),
      ),
      home: const MainScreen(),
    );
  }
}

// --- VERİ MODELİ ---
class Property {
  final String id;
  final String district;
  final String neighborhood;
  final double price;
  final int grossM2;
  final int netM2;
  final String roomCount;
  final int buildingAge;
  final String heating;
  final int floor;
  final int? numFloors;
  final String floorLocationText;
  final bool isFurnished;
  final bool isLoanAvailable;
  final bool balcony;
  final String imageUrl;
  final bool isMyAd;
  final int viewCount;
  final int favoriteCount;

  static const String _fallbackImage =
      'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?q=80&w=2000';
  static const List<String> _sampleImages = [
    'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?q=80&w=1600',
    'https://images.unsplash.com/photo-1600047509807-ba8f99d2cdde?q=80&w=1600',
    'https://images.unsplash.com/photo-1580587771525-78b9dba3b91d?q=80&w=1600',
    'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?q=80&w=1600',
    'https://images.unsplash.com/photo-1484154218962-a197022b5858?q=80&w=1600',
    'https://images.unsplash.com/photo-1489376646075-cd00ac377029?q=80&w=1600',
    'https://images.unsplash.com/photo-1505691938895-1758d7feb511?q=80&w=1600',
    'https://images.unsplash.com/photo-1505691938895-83b0c4571a10?q=80&w=1600',
  ];

  Property({
    required this.id,
    required this.district,
    required this.neighborhood,
    required this.price,
    required this.grossM2,
    required this.netM2,
    required this.roomCount,
    required this.buildingAge,
    required this.heating,
    required this.floor,
    this.numFloors,
    this.floorLocationText = '',
    required this.isFurnished,
    required this.isLoanAvailable,
    required this.imageUrl,
    this.isMyAd = false,
    this.viewCount = 0,
    this.favoriteCount = 0,
    this.balcony = false,
  });

  factory Property.fromApi(Map<String, dynamic> json) {
    final priceRaw = json['price'];
    final grossRaw = json['gross_area'];
    final netRaw = json['net_area'];
    final roomsRaw = json['rooms'];
    final buildingAgeRaw = json['building_age'];
    final floorLocationRaw = json['floor_location'];
    final furnishedRaw = json['furnished'];
    final balconyRaw = json['balcony'];
    final loanRaw = json['available_loan'];
    final idStr = (json['id'] ?? '').toString();
    final seed =
        '$idStr-${json['district'] ?? ''}-${json['neighborhood'] ?? ''}';
    final imageRaw = (json['image_url'] ?? '').toString();
    final imageUrl = imageRaw.isNotEmpty ? imageRaw : _pickSampleImage(seed);

    return Property(
      id: (json['id'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      neighborhood: (json['neighborhood'] ?? '').toString(),
      price: (priceRaw is num)
          ? priceRaw.toDouble()
          : double.tryParse(priceRaw?.toString() ?? '') ?? 0,
      grossM2: (grossRaw is num)
          ? grossRaw.toInt()
          : int.tryParse(grossRaw?.toString() ?? '') ??
                (netRaw is num ? netRaw.toInt() : 0),
      netM2: (netRaw is num)
          ? netRaw.toInt()
          : int.tryParse(netRaw?.toString() ?? '') ?? 0,
      roomCount: (roomsRaw ?? '').toString(),
      buildingAge: (buildingAgeRaw is num)
          ? buildingAgeRaw.toInt()
          : int.tryParse(buildingAgeRaw?.toString() ?? '') ?? 0,
      heating: (json['heating'] ?? '').toString(),
      floor: _parseFloorToInt((floorLocationRaw ?? '').toString()),
        numFloors: (json['num_floors'] is num)
          ? (json['num_floors'] as num).toInt()
          : int.tryParse((json['num_floors'] ?? '').toString()),
      floorLocationText: (floorLocationRaw ?? '').toString(),
      isFurnished: _parseFurnished(furnishedRaw),
      isLoanAvailable: _parseBoolLoose(loanRaw, fallback: true),
      balcony: _parseBoolLoose(balconyRaw),
      imageUrl: imageUrl,
      viewCount: 0,
      favoriteCount: 0,
    );
  }

  static String _pickSampleImage(String seed) {
    if (_sampleImages.isEmpty) return _fallbackImage;
    if (seed.isEmpty) return _sampleImages.first;
    final idx = seed.hashCode.abs() % _sampleImages.length;
    return _sampleImages[idx];
  }

  static int _parseFloorToInt(String floorText) {
    final match = RegExp(r'(\d+)').firstMatch(floorText);
    if (match != null) return int.tryParse(match.group(1)!) ?? 0;
    if (floorText.toLowerCase().contains('zemin')) return 0;
    return 0;
  }

  static bool _parseFurnished(dynamic value) {
    if (value == null) return false;
    final str = value.toString().toLowerCase();
    return str.contains('eşyalı') || str.contains('true') || str == '1';
  }

  Property copyWith({bool? isMyAd}) {
    return Property(
      id: id,
      district: district,
      neighborhood: neighborhood,
      price: price,
      grossM2: grossM2,
      netM2: netM2,
      roomCount: roomCount,
      buildingAge: buildingAge,
      heating: heating,
      floor: floor,
      numFloors: numFloors,
      floorLocationText: floorLocationText,
      isFurnished: isFurnished,
      isLoanAvailable: isLoanAvailable,
      imageUrl: imageUrl,
      isMyAd: isMyAd ?? this.isMyAd,
      viewCount: viewCount,
      favoriteCount: favoriteCount,
      balcony: balcony,
    );
  }

  static bool _parseBoolLoose(dynamic value, {bool fallback = false}) {
    if (value == null) return fallback;
    final s = value.toString().toLowerCase();
    return s == '1' ||
        s == 'true' ||
        s == 'yes' ||
        s.contains('uygun') ||
        s.contains('var');
  }
}

class PropertyPage {
  final List<Property> items;
  final bool hasNext;
  final int nextPage;

  const PropertyPage({
    required this.items,
    required this.hasNext,
    required this.nextPage,
  });
}

class FilterData {
  final String? district;
  final String? neighborhood;
  final String? rooms;
  final String? netMin;
  final String? netMax;
  final String? floor;
  final String? heating;

  const FilterData({
    this.district,
    this.neighborhood,
    this.rooms,
    this.netMin,
    this.netMax,
    this.floor,
    this.heating,
  });

  FilterData copyWith({
    String? district,
    String? neighborhood,
    String? rooms,
    String? netMin,
    String? netMax,
    String? floor,
    String? heating,
  }) {
    return FilterData(
      district: district ?? this.district,
      neighborhood: neighborhood ?? this.neighborhood,
      rooms: rooms ?? this.rooms,
      netMin: netMin ?? this.netMin,
      netMax: netMax ?? this.netMax,
      floor: floor ?? this.floor,
      heating: heating ?? this.heating,
    );
  }
}

class LocationOptions {
  final List<String> districts;
  final Map<String, List<String>> neighborhoods;
  final List<String> rooms;
  final List<String> buildingAges;
  final List<String> floorLocations;
  final List<String> heating;
  final List<double> netAreas;
  final List<double> grossAreas;

  const LocationOptions({
    this.districts = const [],
    this.neighborhoods = const {},
    this.rooms = const [],
    this.buildingAges = const [],
    this.floorLocations = const [],
    this.heating = const [],
    this.netAreas = const [],
    this.grossAreas = const [],
  });
}

class PropertyApi {
  final String baseUrl;

  const PropertyApi({String? baseUrl})
    : baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://10.50.103.240:8000/api',
          );

  Uri _buildUri(String path, Map<String, String?> params) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final qp = <String, String>{};
    params.forEach((k, v) {
      if (v != null && v.isNotEmpty) qp[k] = v;
    });
    return Uri.parse(
      '$normalizedBase$normalizedPath',
    ).replace(queryParameters: qp);
  }

  Future<PropertyPage> fetchProperties({
    String? district,
    String? neighborhood,
    String? rooms,
    String? netMin,
    String? netMax,
    String? floor,
    String? heating,
    int page = 1,
    int limit = 30,
  }) async {
    final uri = _buildUri('/properties', {
      'district': district,
      'neighborhood': neighborhood,
      'rooms': rooms,
      'net_min': netMin,
      'net_max': netMax,
      'floor': floor,
      'heating': heating,
      'page': page.toString(),
      'limit': limit.toString(),
    });

    final resp = await http.get(uri, headers: {'Accept': 'application/json'});
    if (resp.statusCode != 200) {
      throw Exception('Sunucu yanıtı: ${resp.statusCode}');
    }

    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Beklenmeyen yanıt formatı');
    }

    final results = decoded['results'];
    final currentPage = decoded['current_page'] ?? page;
    final totalPages = decoded['total_pages'] ?? page;
    if (results is! List) {
      throw Exception('Beklenmeyen yanıt: results bulunamadı');
    }

    final items = results
        .whereType<Map<String, dynamic>>()
        .map(Property.fromApi)
        .toList();
    final hasNext = totalPages is num && currentPage is num
        ? currentPage < totalPages
        : false;
    final nextPage = (currentPage is num ? currentPage.toInt() : page) + 1;

    return PropertyPage(items: items, hasNext: hasNext, nextPage: nextPage);
  }

  Future<LocationOptions> fetchLocations({String? district}) async {
    final uri = _buildUri('/locations', {'district': district});
    final resp = await http.get(uri, headers: {'Accept': 'application/json'});
    if (resp.statusCode != 200) {
      throw Exception('Konum bilgisi alınamadı');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Beklenmeyen yanıt formatı');
    }

    if (district != null) {
      final nbs =
          (decoded['neighborhoods'] as List?)?.whereType<String>().toList() ??
          [];
      return LocationOptions(neighborhoods: {district: nbs});
    }

    return LocationOptions(
      districts:
          (decoded['districts'] as List?)?.whereType<String>().toList() ?? [],
      neighborhoods: {},
      rooms: (decoded['rooms'] as List?)?.whereType<String>().toList() ?? [],
      buildingAges:
          (decoded['building_ages'] as List?)?.whereType<String>().toList() ??
          [],
      floorLocations:
          (decoded['floor_locations'] as List?)?.whereType<String>().toList() ??
          [],
      heating:
          (decoded['heating'] as List?)?.whereType<String>().toList() ?? [],
      netAreas:
          (decoded['net_areas'] as List?)
              ?.whereType<num>()
              .map((e) => e.toDouble())
              .toList() ??
          [],
      grossAreas:
          (decoded['gross_areas'] as List?)
              ?.whereType<num>()
              .map((e) => e.toDouble())
              .toList() ??
          [],
    );
  }

  Future<double> predictPrice({
    required double roomsNum,
    required double netM2,
    required double buildingAgeYears,
    required String floorLocation,
    double? grossM2,
    String? district,
    String? neighborhood,
    String? heating,
    String? roomsText,
    bool? balcony,
    bool? furnished,
    double? salonCount,
    int? bathrooms,
    String? usingStatus,
    String? fromWho,
    double? facadeScore,
    String? facadeText,
    Map<String, bool>? flags,
  }) async {
    final uri = _buildUri('/predict', {});
    final body = json.encode({
      'rooms_num': roomsNum,
      'rooms': roomsText,
      'salon_count': salonCount,
      'net_m2': netM2,
      'gross_m2': grossM2,
      'building_age_years': buildingAgeYears,
      'floor_location': floorLocation,
      'district': district,
      'neighborhood': neighborhood,
      'heating': heating,
      'balcony': balcony,
      'furnished': furnished,
      'bathrooms': bathrooms,
      'using_status': usingStatus,
      'from_who': fromWho,
      'facade_score': facadeScore,
      'facade_text': facadeText,
      ...?flags,
    });
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    );
    if (resp.statusCode != 200) {
      throw Exception('Tahmin alınamadı');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['predicted_price'] == null) {
      throw Exception('Beklenmeyen tahmin yanıtı');
    }
    return (decoded['predicted_price'] as num).toDouble();
  }

  Future<Property> createProperty(Property p) async {
    final uri = _buildUri('/properties', {});
    final body = {
      'district': p.district,
      'neighborhood': p.neighborhood,
      'price': p.price,
      'gross_area': p.grossM2,
      'net_area': p.netM2,
      'rooms': p.roomCount,
      'building_age': p.buildingAge,
      'floor_location': p.floorLocationText.isNotEmpty
          ? p.floorLocationText
          : '${p.floor}. Kat',
        'num_floors': p.numFloors,
      'heating': p.heating,
      'bathrooms': null,
      'furnished': p.isFurnished ? 'Eşyalı' : 'Boş',
      'available_loan': p.isLoanAvailable,
      'balcony': p.balcony,
      'image_url': p.imageUrl,
    };
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(body),
    );
    if (resp.statusCode != 201) {
      throw Exception('İlan kaydedilemedi: ${resp.body}');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('İlan yanıtı okunamadı');
    }
    return Property.fromApi(decoded);
  }

  Future<Set<String>> fetchFavorites(String userId) async {
    final uri = _buildUri('/favorites', {'user_id': userId});
    final resp = await http.get(uri, headers: {'Accept': 'application/json'});
    if (resp.statusCode != 200) return {};
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) return {};
    final favs = decoded['favorites'] as List?;
    if (favs == null) return {};
    return favs
        .whereType<Map<String, dynamic>>()
        .map((e) => (e['id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> setFavorite(
    String userId,
    String propertyId,
    bool isFavorite,
  ) async {
    final uri = _buildUri('/favorites', {});
    final headers = {'Content-Type': 'application/json'};
    final body = json.encode({'user_id': userId, 'property_id': propertyId});
    late http.Response resp;
    if (isFavorite) {
      resp = await http.post(uri, headers: headers, body: body);
    } else {
      resp = await http.delete(uri, headers: headers, body: body);
    }
    if (resp.statusCode >= 400) {
      throw Exception('Favori güncellenemedi');
    }
  }

  Future<AppUser> registerUser({
    required String username,
    required String email,
    required String password,
  }) async {
    final uri = _buildUri('/auth/register', {});
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'email': email,
        'password': password,
      }),
    );
    if (resp.statusCode != 201) {
      throw Exception('Kayıt başarısız: ${resp.body}');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Kayıt yanıtı okunamadı');
    }
    return AppUser.fromJson(decoded);
  }

  Future<AppUser> loginUser({
    String? username,
    String? email,
    required String password,
  }) async {
    final uri = _buildUri('/auth/login', {});
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'email': email,
        'password': password,
      }),
    );
    if (resp.statusCode != 200) {
      throw Exception('Giriş başarısız: ${resp.body}');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Giriş yanıtı okunamadı');
    }
    return AppUser.fromJson(decoded);
  }

  Future<AppUser> fetchProfile(String userId) async {
    final uri = _buildUri('/auth/profile', {'user_id': userId});
    final resp = await http.get(uri, headers: {'Accept': 'application/json'});
    if (resp.statusCode != 200) {
      throw Exception('Profil alınamadı');
    }
    final decoded = json.decode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Profil yanıtı okunamadı');
    }
    return AppUser.fromJson(decoded);
  }
}

// --- ANA EKRAN VE STATE YÖNETİMİ ---
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final PropertyApi _api = const PropertyApi();
  AppUser _currentUser = AppUser.guest;
  int _selectedIndex = 0;
  final Set<String> _favoriteIds = {};
  int _currentPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  FilterData? _activeFilters;
  bool _isLoading = false;
  String? _errorMessage;
  LocationOptions _locationOptions = const LocationOptions();

  // --- ANA VERİ LİSTESİ ---
  List<Property> _properties = [];

  @override
  void initState() {
    super.initState();
    _fetchProperties(reset: true);
    _fetchLocations();
    _fetchFavorites();
  }

  void _toggleFavorite(String id) {
    final willBeFav = !_favoriteIds.contains(id);
    setState(() {
      if (willBeFav) {
        _favoriteIds.add(id);
      } else {
        _favoriteIds.remove(id);
      }
    });
    _api.setFavorite(_currentUser.id, id, willBeFav).catchError((_) {
      // roll back on error
      setState(() {
        if (willBeFav) {
          _favoriteIds.remove(id);
        } else {
          _favoriteIds.add(id);
        }
      });
    });
  }

  Future<Property> _addNewProperty(Property newProp) async {
    final created = await _api.createProperty(newProp);
    setState(() {
      _properties.insert(0, created.copyWith(isMyAd: true));
      _selectedIndex = 3; // Profil sayfasına git (3. index)
    });
    return created;
  }

  Future<void> _fetchProperties({
    bool reset = false,
    FilterData? filters,
  }) async {
    if (reset) {
      _currentPage = 1;
      _hasMore = true;
      _activeFilters = filters ?? _activeFilters;
      _properties = [];
    }

    if (!_hasMore && !reset) return;
    if (_isLoadingMore && !reset) return;

    setState(() {
      _isLoading = reset ? true : _isLoading;
      _isLoadingMore = !reset;
      _errorMessage = null;
    });

    try {
      final page = await _api.fetchProperties(
        district: _activeFilters?.district,
        neighborhood: _activeFilters?.neighborhood,
        rooms: _activeFilters?.rooms,
        netMin: _activeFilters?.netMin,
        netMax: _activeFilters?.netMax,
        floor: _activeFilters?.floor,
        heating: _activeFilters?.heating,
        page: _currentPage,
        limit: 20,
      );

      setState(() {
        _properties = reset ? page.items : [..._properties, ...page.items];
        _hasMore = page.hasNext;
        _currentPage = page.nextPage;
      });
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _fetchLocations() async {
    try {
      final opts = await _api.fetchLocations();
      setState(() => _locationOptions = opts);
    } catch (_) {}
  }

  Future<void> _fetchFavorites() async {
    try {
      final favs = await _api.fetchFavorites(_currentUser.id);
      setState(() {
        _favoriteIds
          ..clear()
          ..addAll(favs);
      });
    } catch (_) {}
  }

  Future<List<String>> _fetchNeighborhoods(String district) async {
    try {
      final opts = await _api.fetchLocations(district: district);
      return opts.neighborhoods[district] ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<void> _setUser(AppUser user) async {
    setState(() => _currentUser = user);
    await _fetchFavorites();
  }

  void _logout() {
    setState(() {
      _currentUser = AppUser.guest;
      _favoriteIds.clear();
    });
  }

  Future<void> _openAuthSheet() async {
    final result = await showModalBottomSheet<AppUser?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: kCardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        bool isRegister = false;
        bool isSubmitting = false;
        final usernameCtrl = TextEditingController();
        final emailCtrl = TextEditingController();
        final passwordCtrl = TextEditingController();
        final formKey = GlobalKey<FormState>();

        return StatefulBuilder(builder: (context, setModalState) {
          Future<void> submit() async {
            if (!formKey.currentState!.validate()) return;
            setModalState(() => isSubmitting = true);
            try {
              AppUser user;
              if (isRegister) {
                user = await _api.registerUser(
                  username: usernameCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  password: passwordCtrl.text,
                );
              } else {
                user = await _api.loginUser(
                  username: usernameCtrl.text.trim().isNotEmpty
                      ? usernameCtrl.text.trim()
                      : null,
                  email: emailCtrl.text.trim().isNotEmpty
                      ? emailCtrl.text.trim()
                      : null,
                  password: passwordCtrl.text,
                );
              }
              if (ctx.mounted) Navigator.of(ctx).pop(user);
            } catch (e) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(e.toString())),
              );
            } finally {
              if (ctx.mounted) setModalState(() => isSubmitting = false);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 24,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isRegister ? 'Kayıt Ol' : 'Giriş Yap',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setModalState(() => isRegister = !isRegister),
                        child: Text(isRegister ? 'Giriş' : 'Kayıt'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: usernameCtrl,
                    decoration: const InputDecoration(labelText: 'Kullanıcı adı'),
                    validator: (v) => (v == null || v.isEmpty) && !isRegister && emailCtrl.text.isEmpty
                        ? 'Kullanıcı adı veya e-posta gerekli'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'E-posta'),
                    validator: (v) => isRegister && (v == null || v.isEmpty)
                        ? 'E-posta gerekli'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Şifre'),
                    validator: (v) => (v == null || v.length < 4)
                        ? 'Min 4 karakter'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : submit,
                      child: isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(isRegister ? 'Kaydol' : 'Giriş yap'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        });
      },
    );

    if (result != null) {
      await _setUser(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeContent(
        properties: _properties,
        favoriteIds: _favoriteIds,
        onToggleFavorite: _toggleFavorite,
        isLoading: _isLoading,
        errorMessage: _errorMessage,
        onRefresh: () => _fetchProperties(reset: true),
        onLoadMore: () => _fetchProperties(reset: false),
        hasMore: _hasMore,
        isLoadingMore: _isLoadingMore,
        onFiltersChanged: (filters) =>
            _fetchProperties(reset: true, filters: filters),
        locationOptions: _locationOptions,
        fetchNeighborhoods: _fetchNeighborhoods,
      ),
      AddAdContent(
        onPublish: _addNewProperty,
        options: _locationOptions,
        fetchNeighborhoods: _fetchNeighborhoods,
      ),
      FavoritesContent(
        properties: _properties,
        favoriteIds: _favoriteIds,
        onToggleFavorite: _toggleFavorite,
      ),
      ProfileContent(
        user: _currentUser,
        onLoginTap: _openAuthSheet,
        onLogout: _logout,
        myProperties: _properties.where((p) => p.isMyAd).toList(),
      ),
    ];

    return Container(
      decoration: const BoxDecoration(gradient: kBgGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: pages[_selectedIndex],
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Colors.white10, width: 0.5)),
          ),
          child: BottomNavigationBar(
            backgroundColor: Colors.black.withOpacity(0.4),
            elevation: 0,
            selectedItemColor: kAccentColor,
            unselectedItemColor: Colors.white54,
            currentIndex: _selectedIndex,
            type: BottomNavigationBarType.fixed,
            onTap: (index) => setState(() => _selectedIndex = index),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: "Ana Sayfa",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.add_circle_outline, size: 32),
                label: "İlan Ekle",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.favorite_rounded),
                label: "Favoriler",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded),
                label: "Profil",
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- 2. SEKME: İLAN EKLEME ---
class AddAdContent extends StatefulWidget {
  final Future<Property> Function(Property) onPublish;
  final LocationOptions options;
  final Future<List<String>> Function(String) fetchNeighborhoods;
  const AddAdContent({
    super.key,
    required this.onPublish,
    required this.options,
    required this.fetchNeighborhoods,
  });

  @override
  State<AddAdContent> createState() => _AddAdContentState();
}

class _AddAdContentState extends State<AddAdContent> {
  final _formKey = GlobalKey<FormState>();
  final PropertyApi _api = const PropertyApi();
  final TextEditingController _districtCtrl = TextEditingController();
  final TextEditingController _neighborhoodCtrl = TextEditingController();
  final TextEditingController _grossCtrl = TextEditingController();
  final TextEditingController _netCtrl = TextEditingController();
  final TextEditingController _roomsCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _floorCtrl = TextEditingController();
  final TextEditingController _buildingFloorsCtrl = TextEditingController();
  final TextEditingController _heatingCtrl = TextEditingController();
  final TextEditingController _bathCtrl = TextEditingController();
  bool _hasBalcony = false;
  double? _predictedPrice;
  bool _isPredicting = false;
  bool _isSubmitting = false;
  String? _selectedDistrict;
  List<String> _neighborhoodOptions = [];

  @override
  void initState() {
    super.initState();
    _heatingCtrl.text = widget.options.heating.isNotEmpty
        ? widget.options.heating.first
        : "";
    _roomsCtrl.text = widget.options.rooms.isNotEmpty
        ? widget.options.rooms.first
        : "3+1";
    _floorCtrl.text = widget.options.floorLocations.isNotEmpty
        ? widget.options.floorLocations.first
        : "";
    _ageCtrl.text = widget.options.buildingAges.isNotEmpty
        ? widget.options.buildingAges.first
        : "0-5";
    _bathCtrl.text = "1";
    if (widget.options.districts.isNotEmpty) {
      _selectedDistrict = widget.options.districts.first;
      _districtCtrl.text = _selectedDistrict!;
      _loadNeighborhoods(_selectedDistrict!);
    }
  }

  Future<void> _loadNeighborhoods(String district) async {
    final nbs = await widget.fetchNeighborhoods(district);
    setState(() => _neighborhoodOptions = nbs);
    if (nbs.isNotEmpty) {
      _neighborhoodCtrl.text = nbs.first;
    }
  }

  @override
  void dispose() {
    _districtCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _grossCtrl.dispose();
    _netCtrl.dispose();
    _roomsCtrl.dispose();
    _ageCtrl.dispose();
    _floorCtrl.dispose();
    _buildingFloorsCtrl.dispose();
    _heatingCtrl.dispose();
    _bathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    );

    final bottomBarHeight = 120.0;

    return SafeArea(
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 20, 20, bottomBarHeight + 30),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Evimin değerini öğrenmek istiyorum",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      "Temel alanları doldur; tahmin ve ilan butonları altta hep görünür.",
                      style: TextStyle(color: kTextSecondary, fontSize: 13),
                      softWrap: true,
                    ),
                    const SizedBox(height: 20),
                    if (_predictedPrice != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: kCardColor,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: kAccentColor.withOpacity(0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.auto_graph, color: kAccentColor),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                "Tahmini satış fiyatı",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                ),
                              ),
                            ),
                            Text(
                              currencyFormat.format(_predictedPrice),
                              style: const TextStyle(
                                color: kAccentColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_predictedPrice != null) const SizedBox(height: 16),
                    const Text(
                      "Temel bilgiler",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextWithChips(
                            "Brüt m²",
                            _grossCtrl,
                            keyboardType: TextInputType.number,
                            validator: _validatePositiveInt,
                            helper: "m² (Gross)",
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextWithChips(
                            "Net m²",
                            _netCtrl,
                            keyboardType: TextInputType.number,
                            validator: _validatePositiveInt,
                            helper: "m² (Net)",
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDropdownWithManual(
                      label: "Oda sayısı",
                      controller: _roomsCtrl,
                      icon: Icons.bed,
                      items: widget.options.rooms.isNotEmpty
                          ? widget.options.rooms
                          : ["1+0", "1+1", "2+1", "3+1", "4+1"],
                      validator: _validateRoomFormat,
                      helper: "3+1 gibi",
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildDistrictDropdown()),
                        const SizedBox(width: 12),
                        Expanded(child: _buildNeighborhoodDropdown()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdownWithManual(
                            label: "Bina yaşı",
                            controller: _ageCtrl,
                            icon: Icons.calendar_month,
                            items: widget.options.buildingAges.isNotEmpty
                                ? widget.options.buildingAges
                                : ["0", "0-5", "5-10", "10-20", "20+"],
                            validator: _validateNonNegativeIntAllowRanges,
                            helper: "Örn: 0-5",
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _buildingFloorsCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            validator: _validatePositiveInt,
                            decoration: const InputDecoration(
                              hintText: "Bina katı (toplam)",
                              prefixIcon: Icon(Icons.apartment, color: Colors.white54),
                              helperText: "Kaç katlı bina",
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDropdownWithManual(
                      label: "Bulunduğu kat",
                      controller: _floorCtrl,
                      icon: Icons.stairs,
                      items: widget.options.floorLocations.isNotEmpty
                          ? widget.options.floorLocations
                          : [
                              "Zemin",
                              "1",
                              "2",
                              "3",
                              "4",
                              "5",
                              "6-10",
                              "10+",
                            ],
                      validator: _validateRequired,
                      helper: "Evin bulunduğu kat",
                    ),
                    const SizedBox(height: 12),
                    _buildDropdownWithManual(
                      label: "Isıtma",
                      controller: _heatingCtrl,
                      icon: Icons.fireplace,
                      items: widget.options.heating.isNotEmpty
                          ? widget.options.heating
                          : ["Kombi", "Merkezi", "Yerden"],
                      validator: _validateRequired,
                      helper: "Isıtma sistemi",
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bathCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      validator: _validatePositiveInt,
                      decoration: const InputDecoration(
                        hintText: "Banyo sayısı",
                        prefixIcon: Icon(
                          Icons.bathtub_outlined,
                          color: Colors.white54,
                        ),
                        helperText: "Banyo sayısı",
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      activeColor: kAccentColor,
                      title: const Text("Balkon"),
                      value: _hasBalcony,
                      onChanged: (v) => setState(() => _hasBalcony = v),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "Bu bilgiler fiyat tahmini ve ilan için yeterli.",
                      style: TextStyle(color: kTextSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  border: const Border(
                    top: BorderSide(color: Colors.white10, width: 0.5),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 12,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isPredicting ? null : _handlePredict,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: kAccentColor,
                              side: const BorderSide(color: kAccentColor),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: Colors.white.withOpacity(0.04),
                            ),
                            icon: _isPredicting
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: kAccentColor,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome),
                            label: Text(
                              _predictedPrice == null
                                  ? "Fiyatı Tahmin Et"
                                  : "Tahmin: ${currencyFormat.format(_predictedPrice)}",
                              style: const TextStyle(color: kAccentColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: kAccentGradient,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: kAccentColor.withOpacity(0.3),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _isSubmitting ? null : _submit,
                              child: _isSubmitting
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : const Text(
                                      "İlanı Oluştur",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      "Zorunlu: Brüt m², Net m², Oda sayısı, İlçe, Mahalle, Bina yaşı, Bina katı, Bulunduğu kat, Isıtma, Banyo, Balkon.",
                      style: TextStyle(color: kTextSecondary, fontSize: 11),
                      softWrap: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDistrictDropdown() {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      dropdownColor: kCardColor,
      value: _selectedDistrict,
      hint: const Text("İlçe seçin", style: TextStyle(color: Colors.white54)),
      items: widget.options.districts
          .map((d) => DropdownMenuItem(
                value: d,
                child: Text(d, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: (val) {
        setState(() {
          _selectedDistrict = val;
          _districtCtrl.text = val ?? '';
          _neighborhoodCtrl.clear();
          _neighborhoodOptions = [];
        });
        if (val != null) {
          _loadNeighborhoods(val);
        }
      },
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        filled: true,
        fillColor: kCardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (v) =>
          (v == null || v.isEmpty) && _districtCtrl.text.trim().isEmpty
          ? "İlçe gerekli"
          : null,
    );
  }

  Widget _buildNeighborhoodDropdown() {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      dropdownColor: kCardColor,
      value: _neighborhoodOptions.contains(_neighborhoodCtrl.text)
          ? _neighborhoodCtrl.text
          : null,
      hint: const Text("Mahalle", style: TextStyle(color: Colors.white54)),
      items: _neighborhoodOptions
          .map((n) => DropdownMenuItem(
                value: n,
                child: Text(n, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: (val) => setState(() => _neighborhoodCtrl.text = val ?? ''),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        filled: true,
        fillColor: kCardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (v) =>
          (v == null || v.isEmpty) && _neighborhoodCtrl.text.trim().isEmpty
          ? "Mahalle gerekli"
          : null,
    );
  }

  Widget _buildDropdownWithManual({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required List<String> items,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    String? helper,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          isExpanded: true,
          dropdownColor: kCardColor,
          value: items.contains(controller.text) ? controller.text : null,
          hint: Text(
            "Listeden seç veya yaz",
            style: const TextStyle(color: Colors.white54),
          ),
          items: items
              .map((d) => DropdownMenuItem(
                    value: d,
                    child: Text(d, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (val) => setState(() => controller.text = val ?? ''),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            filled: true,
            fillColor: kCardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white),
          validator: validator,
          decoration: InputDecoration(
            hintText: "$label (manuel)",
            prefixIcon: Icon(icon, color: Colors.white54),
            helperText: helper,
          ),
        ),
      ],
    );
  }

  Widget _buildTextWithChips(
    String label,
    TextEditingController controller, {
    List<String> suggestions = const [],
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    String? helper,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (suggestions.isNotEmpty)
              Text(
                "Listeden seç veya yaz",
                style: const TextStyle(color: kTextSecondary, fontSize: 11),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white),
          validator: validator,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.square_foot, color: Colors.white54),
            hintText: label,
            helperText: helper,
          ),
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: suggestions
                  .take(8)
                  .map(
                    (s) => ChoiceChip(
                      label: Text(s),
                      selected: controller.text == s,
                      selectedColor: kAccentColor,
                      backgroundColor: kCardColor,
                      labelStyle: TextStyle(
                        color: controller.text == s
                            ? Colors.black
                            : Colors.white,
                      ),
                      onSelected: (_) => setState(() => controller.text = s),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }

  String? _validatePositiveInt(String? value) {
    if (value == null || value.trim().isEmpty) return "Bu alan zorunlu";
    final parsed = int.tryParse(value);
    if (parsed == null || parsed <= 0) return "Pozitif tam sayı girin";
    return null;
  }

  String? _validateNonNegativeIntAllowRanges(String? value) {
    if (value == null || value.trim().isEmpty) return "Bu alan zorunlu";
    final trimmed = value.trim();
    final range = RegExp(r"^(\d+)(-\d+)?|\d+\+");
    if (int.tryParse(trimmed) != null) return null;
    if (range.hasMatch(trimmed)) return null;
    return "Geçerli yaş girin";
  }

  String? _validateRoomFormat(String? value) {
    if (value == null || value.trim().isEmpty) return "Oda sayısı gerekli";
    final regex = RegExp(r"^\d+\+\d+");
    if (!regex.hasMatch(value.trim())) return "Format 3+1 gibi";
    return null;
  }

  String? _validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) return "Bu alan zorunlu";
    return null;
  }

  Future<void> _handlePredict() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isPredicting = true);
    try {
      final roomsNum = _parseRoomsToNumber(_roomsCtrl.text.trim());
      final net = double.parse(_netCtrl.text.trim());
      final ageYears = _parseAgeToYears(_ageCtrl.text.trim());
      final floorText = _floorCtrl.text.trim();
      final predicted = await _api.predictPrice(
        roomsNum: roomsNum,
        netM2: net,
        buildingAgeYears: ageYears.toDouble(),
        floorLocation: floorText,
        grossM2: double.tryParse(_grossCtrl.text.trim()),
        district: _districtCtrl.text.trim(),
        neighborhood: _neighborhoodCtrl.text.trim(),
        heating: _heatingCtrl.text.trim(),
        roomsText: _roomsCtrl.text.trim(),
        balcony: _hasBalcony,
        bathrooms: int.tryParse(_bathCtrl.text.trim()),
      );
      setState(() => _predictedPrice = predicted);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Tahmin hazır")));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Tahmin alınamadı: $e")));
      }
    } finally {
      if (mounted) setState(() => _isPredicting = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    double? predicted = _predictedPrice;
    try {
      predicted ??= await _api.predictPrice(
        roomsNum: _parseRoomsToNumber(_roomsCtrl.text.trim()),
        netM2: double.parse(_netCtrl.text.trim()),
        buildingAgeYears: _parseAgeToYears(_ageCtrl.text.trim()).toDouble(),
        floorLocation: _floorCtrl.text.trim(),
        grossM2: double.tryParse(_grossCtrl.text.trim()),
        district: _districtCtrl.text.trim(),
        neighborhood: _neighborhoodCtrl.text.trim(),
        heating: _heatingCtrl.text.trim(),
        roomsText: _roomsCtrl.text.trim(),
        balcony: _hasBalcony,
        bathrooms: int.tryParse(_bathCtrl.text.trim()),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Tahmin alınamadı: $e")));
      }
      return;
    }

    final gross = int.tryParse(_grossCtrl.text.trim()) ?? 0;
    final net = int.tryParse(_netCtrl.text.trim()) ?? 0;
    final floorInt = Property._parseFloorToInt(_floorCtrl.text.trim());
    final age = _parseAgeToYears(_ageCtrl.text.trim());

    final newAd = Property(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      district: _districtCtrl.text.trim(),
      neighborhood: _neighborhoodCtrl.text.trim(),
      price: predicted,
      grossM2: gross,
      netM2: net,
      roomCount: _roomsCtrl.text.trim(),
      buildingAge: age,
      heating: _heatingCtrl.text.trim(),
      floor: floorInt,
      numFloors: int.tryParse(_buildingFloorsCtrl.text.trim()),
      floorLocationText: _floorCtrl.text.trim(),
      isFurnished: false,
      isLoanAvailable: true,
      balcony: _hasBalcony,
      imageUrl: Property._fallbackImage,
      isMyAd: true,
      viewCount: 0,
      favoriteCount: 0,
    );

    try {
      await widget.onPublish(newAd);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("İlan kaydedildi")));
        setState(() => _predictedPrice = predicted);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Kaydedilemedi: $e")));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  double _parseRoomsToNumber(String text) {
    final parts = text.split('+');
    final base = parts.isNotEmpty ? double.tryParse(parts[0].trim()) ?? 0 : 0;
    final living = parts.length > 1 ? double.tryParse(parts[1].trim()) ?? 0 : 0;
    return base + living * 0.5;
  }

  int _parseAgeToYears(String text) {
    final trimmed = text.trim();
    if (trimmed.contains('-')) {
      final bits = trimmed.split('-');
      return int.tryParse(bits.first) ?? 0;
    }
    if (trimmed.endsWith('+')) {
      return int.tryParse(trimmed.replaceAll('+', '')) ?? 0;
    }
    return int.tryParse(trimmed) ?? 0;
  }
}

// --- 3. SEKME: FAVORİLER ---
class FavoritesContent extends StatelessWidget {
  final List<Property> properties;
  final Set<String> favoriteIds;
  final Function(String) onToggleFavorite;

  const FavoritesContent({
    super.key,
    required this.properties,
    required this.favoriteIds,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final favProperties = properties
        .where((p) => favoriteIds.contains(p.id))
        .toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              "Favorilerim",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: favProperties.isEmpty
                ? const Center(
                    child: Text(
                      "Henüz favori ilanınız yok.",
                      style: TextStyle(color: kTextSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: favProperties.length,
                    itemBuilder: (context, index) {
                      final prop = favProperties[index];
                      return PropertyCard(
                        property: prop,
                        isFavorite: true,
                        onToggleFavorite: () => onToggleFavorite(prop.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// --- 4. SEKME: PROFİL VE İLANLARIM ---
class ProfileContent extends StatelessWidget {
  final List<Property> myProperties;
  final AppUser user;
  final VoidCallback onLoginTap;
  final VoidCallback onLogout;
  const ProfileContent({
    super.key,
    required this.myProperties,
    required this.user,
    required this.onLoginTap,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            CircleAvatar(
              radius: 50,
              backgroundColor: Colors.white10,
              child: Text(
                user.username.isNotEmpty
                    ? user.username[0].toUpperCase()
                    : '👤',
                style: const TextStyle(fontSize: 26),
              ),
            ),
            const SizedBox(height: 15),
            Text(
              user.username.isEmpty ? 'Misafir' : user.username,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text(
              user.email.isEmpty ? 'Giriş yapın' : user.email,
              style: const TextStyle(color: kTextSecondary),
            ),
            const SizedBox(height: 16),
            if (user.isGuest)
              ElevatedButton.icon(
                onPressed: onLoginTap,
                icon: const Icon(Icons.login),
                label: const Text('Giriş yap / Kayıt ol'),
              )
            else
              OutlinedButton.icon(
                onPressed: onLogout,
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                label: const Text('Çıkış yap'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                ),
              ),
            const SizedBox(height: 30),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Yayındaki İlanlarım (${myProperties.length})",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 15),
            if (myProperties.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: kCardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.house_siding, size: 40, color: Colors.white24),
                    SizedBox(height: 10),
                    Text(
                      "Henüz ilan eklemediniz.",
                      style: TextStyle(color: kTextSecondary),
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: myProperties.length,
                itemBuilder: (context, index) {
                  final prop = myProperties[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kCardColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.network(
                            prop.imageUrl,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Container(
                              width: 100,
                              height: 100,
                              color: Colors.grey,
                              child: const Icon(
                                Icons.broken_image,
                                size: 40,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prop.neighborhood,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                prop.district,
                                style: const TextStyle(
                                  color: kTextSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _buildStat(
                                    Icons.remove_red_eye,
                                    "${prop.viewCount}",
                                  ),
                                  const SizedBox(width: 15),
                                  _buildStat(
                                    Icons.favorite,
                                    "${prop.favoriteCount}",
                                    color: Colors.redAccent,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 30),
            _buildProfileOption(Icons.settings, "Uygulama Ayarları"),
            _buildProfileOption(Icons.history, "Geçmiş İşlemler"),
            _buildProfileOption(Icons.help, "Destek"),
          ],
        ),
      ),
    );
  }

  Widget _buildStat(
    IconData icon,
    String val, {
    Color color = Colors.white70,
  }) => Row(
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 5),
      Text(
        val,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    ],
  );
  Widget _buildProfileOption(IconData icon, String title) => Container(
    margin: const EdgeInsets.only(bottom: 15),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.05),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        Icon(icon, color: Colors.white70, size: 22),
        const SizedBox(width: 15),
        Text(title, style: const TextStyle(fontSize: 16)),
        const Spacer(),
        const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white24),
      ],
    ),
  );
}

// --- 1. SEKME: İLAN LİSTESİ (HomeScreen) ---
class HomeContent extends StatelessWidget {
  final List<Property> properties;
  final Set<String> favoriteIds;
  final Function(String) onToggleFavorite;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;
  final bool hasMore;
  final bool isLoadingMore;
  final void Function(FilterData) onFiltersChanged;
  final LocationOptions locationOptions;
  final Future<List<String>> Function(String district) fetchNeighborhoods;

  const HomeContent({
    super.key,
    required this.properties,
    required this.favoriteIds,
    required this.onToggleFavorite,
    required this.isLoading,
    required this.errorMessage,
    required this.onRefresh,
    required this.onLoadMore,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onFiltersChanged,
    required this.locationOptions,
    required this.fetchNeighborhoods,
  });

  void _showFilterModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kBgColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => FilterModal(
        onApply: onFiltersChanged,
        options: locationOptions,
        fetchNeighborhoods: fetchNeighborhoods,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Konum",
                          style: TextStyle(color: kTextSecondary, fontSize: 12),
                        ),
                        SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              FontAwesomeIcons.locationDot,
                              color: kAccentColor,
                              size: 16,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "İstanbul, Tümü",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => _showFilterModal(context),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: kAccentGradient,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: kAccentColor.withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.tune,
                          color: Colors.black,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const TextField(
                  style: TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: "İlçe, Mahalle veya Proje ara...",
                    prefixIcon: Icon(Icons.search, color: Colors.white54),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0EA5E9), Color(0xFF22C55E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              "AI destekli fiyat tahmini",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              "Evini listele, tahmin al, tek tıkla paylaş.",
                              style: TextStyle(color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.auto_awesome,
                        color: Colors.black87,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: kAccentColor,
              onRefresh: onRefresh,
              child: Builder(
                builder: (context) {
                  if (isLoading && properties.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 60),
                        Center(
                          child: CircularProgressIndicator(color: kAccentColor),
                        ),
                      ],
                    );
                  }

                  if (errorMessage != null && properties.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.redAccent.withOpacity(0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Sunucuya bağlanılamadı",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                errorMessage!,
                                style: const TextStyle(color: kTextSecondary),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kAccentColor,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: () => onRefresh(),
                                icon: const Icon(Icons.refresh),
                                label: const Text("Tekrar Dene"),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  if (properties.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: const [
                        SizedBox(height: 60),
                        Center(
                          child: Text(
                            "Henüz ilan bulunamadı.",
                            style: TextStyle(color: kTextSecondary),
                          ),
                        ),
                      ],
                    );
                  }

                  return NotificationListener<ScrollNotification>(
                    onNotification: (scroll) {
                      if (hasMore &&
                          !isLoadingMore &&
                          scroll.metrics.pixels >=
                              scroll.metrics.maxScrollExtent - 200) {
                        onLoadMore();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      itemCount: properties.length + (hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= properties.length) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: isLoadingMore
                                  ? const CircularProgressIndicator(
                                      color: kAccentColor,
                                    )
                                  : const Text(
                                      "Daha fazla ilan yok",
                                      style: TextStyle(color: kTextSecondary),
                                    ),
                            ),
                          );
                        }
                        final prop = properties[index];
                        return FadeInUp(
                          delay: Duration(milliseconds: index * 100),
                          child: PropertyCard(
                            property: prop,
                            isFavorite: favoriteIds.contains(prop.id),
                            onToggleFavorite: () => onToggleFavorite(prop.id),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- GELİŞMİŞ FİLTRE MODALI (TÜM KRİTERLER EKLENDİ) ---
class FilterModal extends StatefulWidget {
  final void Function(FilterData) onApply;
  final LocationOptions options;
  final Future<List<String>> Function(String district) fetchNeighborhoods;
  const FilterModal({
    super.key,
    required this.onApply,
    required this.options,
    required this.fetchNeighborhoods,
  });

  @override
  State<FilterModal> createState() => _FilterModalState();
}

class _FilterModalState extends State<FilterModal> {
  late Map<String, List<String>> _neighborhoods;
  bool _loadingNeighborhoods = false;

  String? _selectedDistrict;
  String? _selectedNeighborhood;
  int _listingType = 0; // 0: Satılık, 1: Kiralık
  RangeValues _priceRange = const RangeValues(2000000, 50000000);
  String _selectedRoom = "3+1";
  String _selectedAge = "0-5";
  String _selectedHeating = "Kombi";
  bool _isFurnished = false;
  bool _isLoanAvailable = true;
  bool _hasBalcony = false;
  bool _hasElevator = true;
  bool _hasParking = true;
  final TextEditingController _netMinCtrl = TextEditingController();
  final TextEditingController _netMaxCtrl = TextEditingController();
  final TextEditingController _floorCtrl = TextEditingController();
  final TextEditingController _heatingCtrl = TextEditingController();
  final TextEditingController _roomsCtrl = TextEditingController();
  final TextEditingController _districtManualCtrl = TextEditingController();
  final TextEditingController _neighborhoodManualCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _neighborhoods = Map<String, List<String>>.from(
      widget.options.neighborhoods,
    );
    _heatingCtrl.text = widget.options.heating.isNotEmpty
        ? widget.options.heating.first
        : _selectedHeating;
    _floorCtrl.text = widget.options.floorLocations.isNotEmpty
        ? widget.options.floorLocations.first
        : "";
    _roomsCtrl.text = _selectedRoom;
  }

  @override
  void dispose() {
    _netMinCtrl.dispose();
    _netMaxCtrl.dispose();
    _floorCtrl.dispose();
    _heatingCtrl.dispose();
    _roomsCtrl.dispose();
    _districtManualCtrl.dispose();
    _neighborhoodManualCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    );

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      padding: const EdgeInsets.fromLTRB(25, 10, 25, 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 50,
              height: 5,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),

          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Detaylı Filtrele",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        // Tüm filtreleri sıfırla
                        _selectedDistrict = null;
                        _selectedNeighborhood = null;
                        _listingType = 0;
                        _priceRange = const RangeValues(2000000, 50000000);
                        _selectedRoom = "3+1";
                        _selectedAge = "0-5";
                        _selectedHeating = "Kombi";
                        _isFurnished = false;
                        _isLoanAvailable = true;
                        _hasBalcony = false;
                        _hasElevator = true;
                        _hasParking = true;
                        _netMinCtrl.clear();
                        _netMaxCtrl.clear();
                        _floorCtrl.text =
                            widget.options.floorLocations.isNotEmpty
                            ? widget.options.floorLocations.first
                            : "";
                        _heatingCtrl.text = widget.options.heating.isNotEmpty
                            ? widget.options.heating.first
                            : "";
                        _roomsCtrl.text = _selectedRoom;
                        _districtManualCtrl.clear();
                        _neighborhoodManualCtrl.clear();
                      }),
                      child: const Text(
                        "Temizle",
                        style: TextStyle(color: kAccentColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // SATILIK / KİRALIK TOGGLE
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: kCardColor,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _buildTypeButton("Satılık", 0)),
                      Expanded(child: _buildTypeButton("Kiralık", 1)),
                    ],
                  ),
                ),
                _buildDivider(),

                // KONUM (İLÇE ve MAHALLE)
                const Text(
                  "Konum",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        dropdownColor: kCardColor,
                        value: _selectedDistrict,
                        hint: const Text(
                          "İlçe Seç",
                          style: TextStyle(color: Colors.white54),
                        ),
                        items: widget.options.districts
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (val) async {
                          setState(() {
                            _selectedDistrict = val;
                            _selectedNeighborhood = null;
                            _loadingNeighborhoods = true;
                          });
                          if (val != null) {
                            final nbs = await widget.fetchNeighborhoods(val);
                            setState(() {
                              _neighborhoods[val] = nbs;
                              _loadingNeighborhoods = false;
                            });
                          } else {
                            setState(() => _loadingNeighborhoods = false);
                          }
                        },
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 15,
                          ),
                          filled: true,
                          fillColor: kCardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        dropdownColor: kCardColor,
                        value: _selectedNeighborhood,
                        hint: Text(
                          _loadingNeighborhoods ? "Yükleniyor..." : "Mahalle",
                          style: const TextStyle(color: Colors.white54),
                        ),
                        items: _selectedDistrict == null
                            ? []
                            : (_neighborhoods[_selectedDistrict] ?? [])
                                  .map(
                                    (n) => DropdownMenuItem(
                                      value: n,
                                      child: Text(n, overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                        onChanged: (val) =>
                            setState(() => _selectedNeighborhood = val),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 15,
                          ),
                          filled: true,
                          fillColor: kCardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _districtManualCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: "İlçe (manuel)",
                          fillColor: kCardColor,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _neighborhoodManualCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: "Mahalle (manuel)",
                          fillColor: kCardColor,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                _buildDivider(),

                // FİYAT ARALIĞI
                const Text(
                  "Fiyat Aralığı",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                RangeSlider(
                  values: _priceRange,
                  min: 1000000,
                  max: 100000000,
                  activeColor: kAccentColor,
                  inactiveColor: Colors.white10,
                  onChanged: (val) => setState(() => _priceRange = val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      currencyFormat.format(_priceRange.start),
                      style: const TextStyle(
                        color: kTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      currencyFormat.format(_priceRange.end),
                      style: const TextStyle(
                        color: kTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                _buildDivider(),

                // M² (Brüt/Net)
                const Text(
                  "Metrekare (m²)",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildInput("Min m²", _netMinCtrl)),
                    const SizedBox(width: 15),
                    Expanded(child: _buildInput("Max m²", _netMaxCtrl)),
                  ],
                ),
                _buildDivider(),

                // ODA SAYISI
                const Text(
                  "Oda Sayısı",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children:
                      (widget.options.rooms.isNotEmpty
                              ? widget.options.rooms
                              : ["1+0", "1+1", "2+1", "3+1", "4+1"])
                          .map(
                            (item) => _buildChip(
                              item,
                              _selectedRoom == item,
                              (val) => setState(() {
                                _selectedRoom = item;
                                _roomsCtrl.text = item;
                              }),
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _roomsCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: "Oda sayısını yaz (3+1)",
                    fillColor: kCardColor,
                    filled: true,
                    border: OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                ),
                _buildDivider(),

                // BİNA YAŞI
                const Text(
                  "Bina Yaşı",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: ["0", "0-5", "5-10", "10-20", "20+"]
                      .map(
                        (item) => _buildChip(
                          item,
                          _selectedAge == item,
                          (val) => setState(() => _selectedAge = item),
                        ),
                      )
                      .toList(),
                ),
                _buildDivider(),

                // BULUNDUĞU KAT
                const Text(
                  "Bulunduğu Kat",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children:
                      (widget.options.floorLocations.isNotEmpty
                              ? widget.options.floorLocations
                              : [
                                  "Zemin",
                                  "1",
                                  "2",
                                  "3",
                                  "4",
                                  "5",
                                  "6-10",
                                  "10+",
                                  "Çatı",
                                ]) // allow free text below
                          .map(
                            (item) => _buildChip(
                              item,
                              _floorCtrl.text == item,
                              (val) => setState(() => _floorCtrl.text = item),
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _floorCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: "Kat bilgisi yaz",
                    fillColor: kCardColor,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                _buildDivider(),

                // ISITMA TİPİ
                const Text(
                  "Isıtma",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children:
                      (widget.options.heating.isNotEmpty
                              ? widget.options.heating
                              : ["Kombi", "Merkezi", "Yerden", "Klima", "Soba"])
                          .map(
                            (item) => _buildChip(
                              item,
                              _heatingCtrl.text == item,
                              (val) => setState(() {
                                _selectedHeating = item;
                                _heatingCtrl.text = item;
                              }),
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _heatingCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: "Isıtma tipini yaz",
                    fillColor: kCardColor,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                _buildDivider(),

                // EKSTRA ÖZELLİKLER (Switchler)
                const Text(
                  "Özellikler",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                _buildSwitch(
                  "Eşyalı",
                  _isFurnished,
                  (v) => setState(() => _isFurnished = v),
                ),
                _buildSwitch(
                  "Kredi Uygunluk",
                  _isLoanAvailable,
                  (v) => setState(() => _isLoanAvailable = v),
                ),
                _buildSwitch(
                  "Balkon",
                  _hasBalcony,
                  (v) => setState(() => _hasBalcony = v),
                ),
                _buildSwitch(
                  "Asansör",
                  _hasElevator,
                  (v) => setState(() => _hasElevator = v),
                ),
                _buildSwitch(
                  "Otopark",
                  _hasParking,
                  (v) => setState(() => _hasParking = v),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAccentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              onPressed: () {
                final data = FilterData(
                  district: _districtManualCtrl.text.trim().isNotEmpty
                      ? _districtManualCtrl.text.trim()
                      : _selectedDistrict,
                  neighborhood: _neighborhoodManualCtrl.text.trim().isNotEmpty
                      ? _neighborhoodManualCtrl.text.trim()
                      : _selectedNeighborhood,
                  rooms: _roomsCtrl.text.trim().isNotEmpty
                      ? _roomsCtrl.text.trim()
                      : _selectedRoom,
                  netMin: _netMinCtrl.text.trim().isEmpty
                      ? null
                      : _netMinCtrl.text.trim(),
                  netMax: _netMaxCtrl.text.trim().isEmpty
                      ? null
                      : _netMaxCtrl.text.trim(),
                  floor: _floorCtrl.text.trim().isEmpty
                      ? null
                      : _floorCtrl.text.trim(),
                  heating: _heatingCtrl.text.trim().isEmpty
                      ? null
                      : _heatingCtrl.text.trim(),
                );
                widget.onApply(data);
                Navigator.pop(context);
              },
              child: const Text(
                "Sonuçları Göster",
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeButton(String text, int index) {
    final isSelected = _listingType == index;
    return GestureDetector(
      onTap: () => setState(() => _listingType = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? kAccentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSwitch(String title, bool val, Function(bool) onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeColor: kAccentColor,
        title: Text(title, style: const TextStyle(fontSize: 15)),
        value: val,
        onChanged: onChanged,
      );
  Widget _buildDivider() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Divider(color: Colors.white.withOpacity(0.1)),
  );
  Widget _buildInput(String hint, TextEditingController controller) =>
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38),
          fillColor: kCardColor,
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 15,
          ),
        ),
      );
  Widget _buildChip(String label, bool isSelected, Function(bool) onSelected) =>
      ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: kAccentColor,
        backgroundColor: kCardColor,
        labelStyle: TextStyle(color: isSelected ? Colors.black : Colors.white),
        onSelected: onSelected,
      );
}

// --- ORTAK KART WIDGETI (HATA KORUMALI RESİM) ---
class PropertyCard extends StatelessWidget {
  final Property property;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  const PropertyCard({
    super.key,
    required this.property,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    );

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PropertyDetailScreen(
            property: property,
            isFavorite: isFavorite,
            onToggleFavorite: onToggleFavorite,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 25),
        height: 300,
        decoration: BoxDecoration(
          color: kCardColor,
          borderRadius: BorderRadius.circular(kBorderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(kBorderRadius),
                    ),
                    child: Hero(
                      tag: property.id,
                      child: Image.network(
                        property.imageUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: Colors.grey[850],
                          child: const Center(
                            child: Icon(
                              Icons.broken_image,
                              size: 50,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 15,
                    right: 15,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          color: Colors.black.withOpacity(0.6),
                          child: Text(
                            currencyFormat.format(property.price),
                            style: const TextStyle(
                              color: kAccentColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 15,
                    left: 15,
                    child: GestureDetector(
                      onTap: onToggleFavorite,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: isFavorite
                              ? const Icon(
                                  Icons.favorite,
                                  color: Colors.redAccent,
                                  size: 20,
                                  key: ValueKey('fav'),
                                )
                              : const Icon(
                                  Icons.favorite_border,
                                  color: Colors.white,
                                  size: 20,
                                  key: ValueKey('unfav'),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${property.district}, ${property.neighborhood}",
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _buildQuickInfo(Icons.bed, property.roomCount),
                            const SizedBox(width: 15),
                            _buildQuickInfo(
                              Icons.square_foot,
                              "${property.grossM2} m²",
                            ),
                            const SizedBox(width: 15),
                            _buildQuickInfo(
                              Icons.layers,
                              property.floorLocationText.isNotEmpty
                                  ? property.floorLocationText
                                  : "${property.floor}. Kat",
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          property.heating,
                          style: const TextStyle(
                            color: kTextSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: Colors.white24,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickInfo(IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 14, color: kTextSecondary),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13)),
    ],
  );
}

// --- DETAY SAYFASI ---
class PropertyDetailScreen extends StatelessWidget {
  final Property property;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  const PropertyDetailScreen({
    super.key,
    required this.property,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    );

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Hero(
              tag: property.id,
              child: Image.network(
                property.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.grey[850],
                  child: const Center(
                    child: Icon(
                      Icons.broken_image,
                      size: 80,
                      color: Colors.white54,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black45, Colors.transparent, kBgColor],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Geri Butonu
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            color: Colors.black.withOpacity(0.2),
                            child: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Paylaş ve Favori Butonları
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              color: Colors.black.withOpacity(0.2),
                              child: const Icon(
                                Icons.share,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: onToggleFavorite,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                color: Colors.black.withOpacity(0.2),
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isFavorite
                                      ? Colors.redAccent
                                      : Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.55,
            minChildSize: 0.25,
            maxChildSize: 0.95,
            builder: (BuildContext context, ScrollController scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: kBgColor,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(35)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 25,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 25),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 20),
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                property.neighborhood,
                                style: const TextStyle(
                                  color: kTextSecondary,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                property.district,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          currencyFormat.format(property.price),
                          style: const TextStyle(
                            color: kAccentColor,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      "İlan Bilgileri",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: kCardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            FontAwesomeIcons.rulerCombined,
                            "Brüt / Net",
                            "${property.grossM2} / ${property.netM2} m²",
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.doorOpen,
                            "Oda Sayısı",
                            property.roomCount,
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.building,
                            "Bina Yaşı",
                            "${property.buildingAge} Yaşında",
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.layerGroup,
                            "Bulunduğu Kat",
                            property.floorLocationText.isNotEmpty
                                ? property.floorLocationText
                                : "${property.floor}. Kat",
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.fire,
                            "Isıtma",
                            property.heating,
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.couch,
                            "Eşya Durumu",
                            property.isFurnished ? "Eşyalı" : "Boş",
                          ),
                          Divider(color: Colors.white10),
                          _buildDetailRow(
                            FontAwesomeIcons.creditCard,
                            "Kredi Uygunluk",
                            property.isLoanAvailable ? "Uygun" : "Uygun Değil",
                            highlightColor: property.isLoanAvailable
                                ? kAccentColor
                                : Colors.redAccent,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 55,
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Center(
                              child: Text(
                                "Mesaj At",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Container(
                            height: 55,
                            decoration: BoxDecoration(
                              color: kAccentColor,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Center(
                              child: Text(
                                "Hemen Ara",
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value, {
    Color? highlightColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: kTextSecondary, size: 18),
          const SizedBox(width: 15),
          Text(
            label,
            style: const TextStyle(color: kTextSecondary, fontSize: 15),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: highlightColor ?? Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
