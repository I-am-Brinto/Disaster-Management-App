import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Global theme controller so the user can switch between light and dark
/// from the profile menu.
final ValueNotifier<ThemeMode> _themeModeNotifier = ValueNotifier<ThemeMode>(
  ThemeMode.light,
);

/// Simple hard‑coded admin codeword for demo purposes.
const String kAdminCodeword = 'ADMIN123';

/// Simple language toggle: false = English, true = Bangla.
final ValueNotifier<bool> _isBanglaNotifier = ValueNotifier<bool>(false);

const String _kPrefsFriendPhone = 'friend_phone_v1';

final DateFormat _dateFormatter = DateFormat('dd-MM-yyyy');
final DateFormat _timeFormatter = DateFormat('HH:mm');

Future<void> _callNumber(String phoneNumber) async {
  final uri = Uri(scheme: 'tel', path: phoneNumber);
  if (!await launchUrl(uri)) {
    // ignore: use_build_context_synchronously
  }
}

String _sanitizePhone(String value) {
  return value.replaceAll(RegExp(r'[\s\-()]'), '');
}

String _normalizeBangladeshPhone(String value) {
  final phone = _sanitizePhone(value.trim());
  if (RegExp(r'^\+880\d{10}$').hasMatch(phone)) {
    return phone;
  }
  if (RegExp(r'^880\d{10}$').hasMatch(phone)) {
    return '+$phone';
  }
  if (RegExp(r'^01\d{9}$').hasMatch(phone)) {
    return '+880${phone.substring(1)}';
  }
  return phone;
}

class UserProfile {
  final String name;
  final String phone;
  final String email;
  final String location;
  final String nid;
  final String bloodGroup;
  final bool isVolunteer;

  const UserProfile({
    required this.name,
    required this.phone,
    required this.email,
    required this.location,
    required this.nid,
    required this.bloodGroup,
    required this.isVolunteer,
  });

  UserProfile copyWith({
    String? name,
    String? phone,
    String? email,
    String? location,
    String? nid,
    String? bloodGroup,
    bool? isVolunteer,
  }) {
    return UserProfile(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      location: location ?? this.location,
      nid: nid ?? this.nid,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      isVolunteer: isVolunteer ?? this.isVolunteer,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'email': email,
    'location': location,
    'nid': nid,
    'bloodGroup': bloodGroup,
    'isVolunteer': isVolunteer,
  };

  static UserProfile fromMap(Map<String, dynamic> map) => UserProfile(
    name: (map['name'] ?? '') as String,
    phone: (map['phone'] ?? '') as String,
    email: (map['email'] ?? '') as String,
    location: (map['location'] ?? '') as String,
    nid: (map['nid'] ?? '') as String,
    bloodGroup: (map['bloodGroup'] ?? '') as String,
    isVolunteer: (map['isVolunteer'] ?? false) as bool,
  );
}

final ValueNotifier<UserProfile?> _profileNotifier =
ValueNotifier<UserProfile?>(null);

class DisasterPost {
  final String id;
  final String title;
  final String body;
  final String location;
  final DateTime createdAt;
  final Set<String> responderIds;

  const DisasterPost({
    required this.id,
    required this.title,
    required this.body,
    required this.location,
    required this.createdAt,
    required this.responderIds,
  });

  DisasterPost copyWith({
    String? id,
    String? title,
    String? body,
    String? location,
    DateTime? createdAt,
    Set<String>? responderIds,
  }) {
    return DisasterPost(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      responderIds: responderIds ?? this.responderIds,
    );
  }

  int get responses => responderIds.length;

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'body': body,
    'location': location,
    'createdAt': createdAt.toIso8601String(),
    'responderIds': responderIds.toList(),
  };

  static DisasterPost fromMap(Map<String, dynamic> map) => DisasterPost(
    id: (map['id'] ?? '') as String,
    title: (map['title'] ?? '') as String,
    body: (map['body'] ?? '') as String,
    location: (map['location'] ?? '') as String,
    createdAt:
    DateTime.tryParse((map['createdAt'] ?? '') as String) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    responderIds: Set<String>.from((map['responderIds'] ?? const []) as List),
  );
}

final ValueNotifier<List<DisasterPost>> _postsNotifier =
ValueNotifier<List<DisasterPost>>(<DisasterPost>[]);

/// Persisted: true if user logged in as admin, false for volunteer.
final ValueNotifier<bool> _isAdminNotifier = ValueNotifier<bool>(false);

class Reporter {
  final String id;
  final String name;
  final String mediaOrganization;
  final String contactNumber;

  const Reporter({
    required this.id,
    required this.name,
    required this.mediaOrganization,
    required this.contactNumber,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'mediaOrganization': mediaOrganization,
    'contactNumber': contactNumber,
  };

  static Reporter fromMap(Map<String, dynamic> map) => Reporter(
    id: (map['id'] ?? '') as String,
    name: (map['name'] ?? '') as String,
    mediaOrganization: (map['mediaOrganization'] ?? '') as String,
    contactNumber: (map['contactNumber'] ?? '') as String,
  );
}

class DonationBankEntry {
  final String id;
  final String type; // 'money' or 'goods'
  final String amountOrItems;
  final String note;

  const DonationBankEntry({
    required this.id,
    required this.type,
    required this.amountOrItems,
    required this.note,
  });

  DonationBankEntry copyWith({
    String? type,
    String? amountOrItems,
    String? note,
  }) {
    return DonationBankEntry(
      id: id,
      type: type ?? this.type,
      amountOrItems: amountOrItems ?? this.amountOrItems,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type,
    'amountOrItems': amountOrItems,
    'note': note,
  };

  static DonationBankEntry fromMap(Map<String, dynamic> map) =>
      DonationBankEntry(
        id: (map['id'] ?? '') as String,
        type: (map['type'] ?? '') as String,
        amountOrItems: (map['amountOrItems'] ?? '') as String,
        note: (map['note'] ?? '') as String,
      );
}

final ValueNotifier<List<Reporter>> _reportersNotifier =
ValueNotifier<List<Reporter>>(<Reporter>[]);

const String _kPrefsProfile = 'profile_v1';
const String _kPrefsPosts = 'posts_v1';
const String _kPrefsIsAdmin = 'is_admin_v1';
const String _kPrefsReporters = 'reporters_v1';
const String _kPrefsDonationBank = 'donation_bank_v1';
const String _kPrefsDonationRemainingFund = 'donation_remaining_fund_v1';

final ValueNotifier<List<DonationBankEntry>> _donationBankNotifier =
ValueNotifier<List<DonationBankEntry>>(<DonationBankEntry>[]);

final ValueNotifier<int> _donationRemainingFundNotifier = ValueNotifier<int>(
  50000,
);

class TutorialLink {
  final String title;
  final String url;
  const TutorialLink(this.title, this.url);
}

const List<TutorialLink> _builtInTutorials = [
  TutorialLink('Flood', 'https://youtu.be/rV1iqRD9EKY?si=pxu2zEGHmbxrxJWq'),
  TutorialLink(
    'Earthquake',
    'https://youtu.be/r5EbbrVXoQw?si=G2IdR_SIsrOJRHQj',
  ),
  TutorialLink('Fire', 'https://youtu.be/GAiw8PexsOU?si=3KHboUYddHO6A9v-'),
  TutorialLink('Cyclone', 'https://youtu.be/TqZ3M7xh8jM?si=jGudmump9Zyz6ciy'),
];

Future<void> _loadPersistedState() async {
  final prefs = await SharedPreferences.getInstance();
  final profileJson = prefs.getString(_kPrefsProfile);
  if (profileJson != null && profileJson.trim().isNotEmpty) {
    final map = jsonDecode(profileJson) as Map<String, dynamic>;
    _profileNotifier.value = UserProfile.fromMap(map);
  }

  final postsJson = prefs.getString(_kPrefsPosts);
  if (postsJson != null && postsJson.trim().isNotEmpty) {
    final list = (jsonDecode(postsJson) as List).cast<Map<String, dynamic>>();
    _postsNotifier.value = list.map(DisasterPost.fromMap).toList();
  }

  _isAdminNotifier.value = prefs.getBool(_kPrefsIsAdmin) ?? false;

  final reportersJson = prefs.getString(_kPrefsReporters);
  if (reportersJson != null && reportersJson.trim().isNotEmpty) {
    final raw = jsonDecode(reportersJson);
    if (raw is List) {
      _reportersNotifier.value = raw
          .map((e) => Reporter.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else {
      _reportersNotifier.value = <Reporter>[];
    }
  }

  final donationJson = prefs.getString(_kPrefsDonationBank);
  if (donationJson != null && donationJson.trim().isNotEmpty) {
    final raw = jsonDecode(donationJson);
    if (raw is List) {
      _donationBankNotifier.value = raw
          .map(
            (e) =>
            DonationBankEntry.fromMap(Map<String, dynamic>.from(e as Map)),
      )
          .toList();
    } else {
      _donationBankNotifier.value = <DonationBankEntry>[];
    }
  }

  _donationRemainingFundNotifier.value =
      prefs.getInt(_kPrefsDonationRemainingFund) ?? 50000;
}

Future<void> _persistProfile() async {
  final prefs = await SharedPreferences.getInstance();
  final profile = _profileNotifier.value;
  if (profile == null) {
    await prefs.remove(_kPrefsProfile);
    return;
  }
  await prefs.setString(_kPrefsProfile, jsonEncode(profile.toMap()));
}

Future<void> _persistPosts() async {
  final prefs = await SharedPreferences.getInstance();
  final posts = _postsNotifier.value;
  await prefs.setString(
    _kPrefsPosts,
    jsonEncode(posts.map((p) => p.toMap()).toList()),
  );
}

Future<void> _persistIsAdmin() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_kPrefsIsAdmin, _isAdminNotifier.value);
}

Future<void> _persistReporters() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _kPrefsReporters,
    jsonEncode(_reportersNotifier.value.map((r) => r.toMap()).toList()),
  );
}

Future<void> _persistDonationBank() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _kPrefsDonationBank,
    jsonEncode(_donationBankNotifier.value.map((e) => e.toMap()).toList()),
  );
}

Future<void> _persistDonationRemainingFund() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(
    _kPrefsDonationRemainingFund,
    _donationRemainingFundNotifier.value,
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadPersistedState();
  _profileNotifier.addListener(() {
    unawaited(_persistProfile());
  });
  _postsNotifier.addListener(() {
    unawaited(_persistPosts());
  });
  _isAdminNotifier.addListener(() {
    unawaited(_persistIsAdmin());
  });
  _reportersNotifier.addListener(() {
    unawaited(_persistReporters());
  });
  _donationBankNotifier.addListener(() {
    unawaited(_persistDonationBank());
  });
  _donationRemainingFundNotifier.addListener(() {
    unawaited(_persistDonationRemainingFund());
  });
  runApp(const DisasterManagementApp());
}

class DisasterManagementApp extends StatelessWidget {
  const DisasterManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isBanglaNotifier,
      builder: (context, isBangla, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: _themeModeNotifier,
          builder: (context, themeMode, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: isBangla ? 'দুর্যোগ ব্যবস্থাপনা' : 'Disaster Management',
              themeMode: themeMode,
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFF2E7D32), // Material Green
                  brightness: Brightness.light,
                ),
                useMaterial3: true,
                brightness: Brightness.light,
                scaffoldBackgroundColor: Colors.white,
                appBarTheme: const AppBarTheme(centerTitle: true),
                pageTransitionsTheme: const PageTransitionsTheme(
                  builders: {
                    TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
                    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
                    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
                    TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
                    TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
                  },
                ),
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFF2E7D32), // Material Green
                  brightness: Brightness.dark,
                ),
                useMaterial3: true,
                brightness: Brightness.dark,
                pageTransitionsTheme: const PageTransitionsTheme(
                  builders: {
                    TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
                    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
                    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
                    TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
                    TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
                  },
                ),
              ),
              initialRoute: '/',
              routes: {
                '/': (_) => const _InitialRouteWidget(),
                '/home': (_) => const _HomeRouteWidget(),
              },
            );
          },
        );
      },
    );
  }
}

/// If user is already logged in (profile persisted), go to home; else show landing.
class _InitialRouteWidget extends StatefulWidget {
  const _InitialRouteWidget();

  @override
  State<_InitialRouteWidget> createState() => _InitialRouteWidgetState();
}

class _InitialRouteWidgetState extends State<_InitialRouteWidget> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_profileNotifier.value != null && mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_profileNotifier.value != null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return const LandingPage();
  }
}

/// Home route: uses persisted isAdmin so session is restored.
class _HomeRouteWidget extends StatelessWidget {
  const _HomeRouteWidget();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isAdminNotifier,
      builder: (context, isAdmin, _) {
        return HomePage(isAdmin: isAdmin, adminOnly: isAdmin);
      },
    );
  }
}

/// Landing page – collects basic info and simulates connection to Gmail/phone/location.
class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  String? _locationText;
  bool _connectingGoogle = false;
  bool _fetchingLocation = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _mockConnectGoogle() async {
    setState(() {
      _connectingGoogle = true;
    });
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _connectingGoogle = false;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Connected with Google.')));
  }

  Future<void> _mockFetchLocation() async {
    if (_fetchingLocation) return;

    setState(() {
      _fetchingLocation = true;
    });

    try {
      // 1. Check if device location/GPS is enabled.
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) return;

        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(
                _isBanglaNotifier.value
                    ? 'লোকেশন চালু করুন'
                    : 'Turn on Location',
              ),
              content: Text(
                _isBanglaNotifier.value
                    ? 'আপনার বর্তমান অবস্থান নিতে ডিভাইসের লোকেশন/GPS চালু করতে হবে।'
                    : 'To fetch your current location, please turn on device Location/GPS.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(_isBanglaNotifier.value ? 'বাতিল' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    await Geolocator.openLocationSettings();
                  },
                  child: Text(
                    _isBanglaNotifier.value
                        ? 'Settings খুলুন'
                        : 'Open Settings',
                  ),
                ),
              ],
            );
          },
        );

        return;
      }

      // 2. Check and request location permission.
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      // 3. If permission is permanently denied, send user to app settings.
      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;

        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(
                _isBanglaNotifier.value
                    ? 'লোকেশন অনুমতি দরকার'
                    : 'Location Permission Required',
              ),
              content: Text(
                _isBanglaNotifier.value
                    ? 'আপনি লোকেশন permission বন্ধ করে রেখেছেন। App Settings থেকে Location permission Allow করুন।'
                    : 'Location permission is blocked. Please allow Location permission from App Settings.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(_isBanglaNotifier.value ? 'বাতিল' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    await Geolocator.openAppSettings();
                  },
                  child: Text(
                    _isBanglaNotifier.value
                        ? 'App Settings খুলুন'
                        : 'Open App Settings',
                  ),
                ),
              ],
            );
          },
        );

        return;
      }

      // 4. If user denies permission normally.
      if (permission == LocationPermission.denied) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isBanglaNotifier.value
                  ? 'লোকেশন permission না দিলে বর্তমান অবস্থান নেওয়া যাবে না।'
                  : 'Current location cannot be fetched without location permission.',
            ),
          ),
        );

        return;
      }

      // 5. Fetch current position.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted) return;

      final locationString =
          '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';

      setState(() {
        _locationText = locationString;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBanglaNotifier.value
                ? 'অবস্থান সফলভাবে সংগ্রহ করা হয়েছে।'
                : 'Location fetched successfully.',
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('LOCATION ERROR: $e');
      debugPrint('LOCATION STACKTRACE: $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBanglaNotifier.value
                ? 'অবস্থান সংগ্রহে ব্যর্থ হয়েছে। GPS/Permission চেক করুন।'
                : 'Failed to fetch location. Please check GPS and permission.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _fetchingLocation = false;
        });
      }
    }
  }

  void _continueToHome() {
    if (_formKey.currentState?.validate() ?? false) {
      final location = (_locationText ?? '').trim();
      if (location.isEmpty) {
        final isBangla = _isBanglaNotifier.value;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isBangla
                  ? 'অব্যাহত রাখতে অবস্থান প্রয়োজন।'
                  : 'Location is required to continue.',
            ),
          ),
        );
        return;
      }
      _profileNotifier.value = UserProfile(
        name: _nameController.text.trim(),
        phone: _normalizeBangladeshPhone(_phoneController.text),
        email: _emailController.text.trim(),
        location: location,
        nid: '',
        bloodGroup: '',
        isVolunteer: false,
      );
      _isAdminNotifier.value = false;
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  void _openAdminPanel() {
    // Open a dedicated admin login page when AP is pressed.
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdminLoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ValueListenableBuilder<bool>(
          valueListenable: _isBanglaNotifier,
          builder: (context, isBangla, _) =>
              Text(isBangla ? 'ইউজার নিবন্ধন' : 'User Registration'),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _openAdminPanel,
              customBorder: const CircleBorder(),
              child: Ink(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primaryContainer,
                ),
                child: const Center(child: Text('AP')),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                'Disaster Response Hub',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Connect your account and share your location to get and provide help quickly.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        hintText: '+8801234567890',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your phone number';
                        }
                        final phone = value.trim();
                        if (!phone.startsWith('+880')) {
                          return 'Phone number must start with +880';
                        }
                        if (phone.length != 14) {
                          return 'Phone number must be +880 followed by 10 digits';
                        }
                        if (!RegExp(r'^\+880\d{10}$').hasMatch(phone)) {
                          return 'Invalid phone number format';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        final v = value?.trim() ?? '';
                        if (v.isEmpty) return 'Please enter your email';
                        if (!RegExp(
                          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.com$',
                        ).hasMatch(v)) {
                          return 'Please enter a valid email ending with .com';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _connectingGoogle ? null : _mockConnectGoogle,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 3,
                ),
                icon: _connectingGoogle
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4285F4),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const Center(
                    child: Text(
                      'G',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                label: Text(
                  _connectingGoogle
                      ? (_isBanglaNotifier.value
                      ? 'সংযোগ করছে…'
                      : 'Connecting…')
                      : (_isBanglaNotifier.value
                      ? 'গুগলের সাথে সংযোগ করুন'
                      : 'Connect with Google'),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _fetchingLocation ? null : _mockFetchLocation,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 2,
                ),
                icon: _fetchingLocation
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.location_on_outlined),
                label: Text(
                  _fetchingLocation
                      ? (_isBanglaNotifier.value
                      ? 'লোকেশন নিচ্ছে...'
                      : 'Fetching location...')
                      : (_isBanglaNotifier.value
                      ? 'বর্তমান অবস্থান ব্যবহার করুন'
                      : 'Use Current Location'),
                ),
              ),
              if (_locationText != null) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.map, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _locationText!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _continueToHome,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                  elevation: 4,
                ),
                child: Text(
                  _isBanglaNotifier.value ? 'চালিয়ে যান' : 'Continue',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Note: This page will use Google Sign‑In, phone OTP, and Google Maps SDK to fetch your precise location.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey[700]),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Admin login page opened after tapping the AP button on the landing screen.
class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codewordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _codewordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_codewordController.text.trim() != kAdminCodeword) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid admin codeword.')));
      return;
    }

    _profileNotifier.value = UserProfile(
      name: _nameController.text.trim(),
      phone: _normalizeBangladeshPhone(_phoneController.text),
      email: _emailController.text.trim(),
      location: '',
      nid: '',
      bloodGroup: '',
      isVolunteer: false,
    );
    _isAdminNotifier.value = true;

    Navigator.of(context).pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isBanglaNotifier.value ? 'অ্যাডমিন লগইন' : 'Admin Login'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Text(
                  'Admin access',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Only authorised admins can use this panel. Enter your details and the admin codeword.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Admin name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter admin name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Admin phone number',
                    hintText: '+8801234567890',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter phone number';
                    }
                    final phone = value.trim();
                    if (!phone.startsWith('+880')) {
                      return 'Phone number must start with +880';
                    }
                    if (phone.length != 14) {
                      return 'Phone number must be +880 followed by 10 digits';
                    }
                    if (!RegExp(r'^\+880\d{10}$').hasMatch(phone)) {
                      return 'Invalid phone number format';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Admin email',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Please enter email';
                    if (!RegExp(
                      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.com$',
                    ).hasMatch(v)) {
                      return 'Please enter a valid email ending with .com';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _codewordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Admin codeword',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter admin codeword';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(32),
                    ),
                    elevation: 4,
                  ),
                  child: Text(
                    _isBanglaNotifier.value
                        ? 'অ্যাডমিন প্যানেলে প্রবেশ করুন'
                        : 'Enter admin panel',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Main home after landing – has Admin and Volunteer modes.
class HomePage extends StatelessWidget {
  final bool isAdmin;
  final bool adminOnly;

  const HomePage({super.key, required this.isAdmin, this.adminOnly = false});

  Drawer _buildProfileDrawer(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final p = _profileNotifier.value;
    final isVolunteer = p?.isVolunteer ?? false;
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person,
                    size: 28,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (p?.name.trim().isNotEmpty ?? false)
                            ? p!.name
                            : (isBangla ? 'ব্যবহারকারী' : 'User'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (p?.email.trim().isNotEmpty ?? false)
                            ? p!.email
                            : (p?.phone ?? ''),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBangla ? 'লোকেশন' : 'Location',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (p?.location.trim().isNotEmpty ?? false)
                          ? p!.location
                          : (isBangla ? 'দেওয়া হয়নি' : 'Not set'),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (!isVolunteer && !isAdmin)
              ListTile(
                leading: const Icon(Icons.volunteer_activism_outlined),
                title: Text(
                  isBangla ? 'স্বেচ্ছাসেবক হোন' : 'Become a Volunteer',
                ),
                onTap: () {
                  Navigator.pop(context);
                  showDialog<void>(
                    context: context,
                    builder: (_) => const _VolunteerRegistrationDialog(),
                  );
                },
              ),
            if (isVolunteer)
              ListTile(
                leading: const Icon(
                  Icons.verified_outlined,
                  color: Colors.green,
                ),
                title: Text(
                  isBangla ? 'নিবন্ধিত স্বেচ্ছাসেবক' : 'Registered Volunteer',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle:
                (p?.bloodGroup.isNotEmpty ?? false) ||
                    (p?.nid.isNotEmpty ?? false)
                    ? Text(
                  [
                    if ((p?.bloodGroup.isNotEmpty ?? false))
                      p!.bloodGroup,
                    if ((p?.nid.isNotEmpty ?? false)) 'NID: ${p!.nid}',
                  ].join('  •  '),
                )
                    : null,
              ),
            ListTile(
              leading: const Icon(Icons.ondemand_video_outlined),
              title: Text(isBangla ? 'টিউটোরিয়াল ভিডিও' : 'Tutorial Videos'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TutorialVideosPage()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(isBangla ? 'প্রোফাইল' : 'Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(isBangla ? 'সেটিংস' : 'Settings'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(isBangla ? 'লগ আউট' : 'Logout'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil('/', (route) => false);
                _profileNotifier.value = null;
                _isAdminNotifier.value = false;
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    if (adminOnly) {
      // Admin‑only mode: only show the admin panel, no volunteer section.
      return Scaffold(
        appBar: AppBar(
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          title: Text(isBangla ? 'অ্যাডমিন প্যানেল' : 'Admin Panel'),
          centerTitle: true,
        ),
        drawer: _buildProfileDrawer(context),
        body: const AdminHomeTab(),
      );
    }

    if (isAdmin) {
      // Admins see both Admin and Volunteer tabs.
      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.account_circle_outlined),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
            title: Text(
              isBangla ? 'দুর্যোগ ব্যবস্থাপনা' : 'Disaster Management',
            ),
            centerTitle: true,
            bottom: TabBar(
              tabs: [
                Tab(text: isBangla ? 'অ্যাডমিন' : 'Admin'),
                Tab(text: isBangla ? 'স্বেচ্ছাসেবক' : 'Volunteer'),
              ],
            ),
          ),
          drawer: _buildProfileDrawer(context),
          body: const TabBarView(
            children: [AdminHomeTab(), VolunteerHomeTab()],
          ),
        ),
      );
    }

    // Volunteers only: bottom nav shell owns appbar + drawer.
    return VolunteerBottomNavShell(drawer: _buildProfileDrawer(context));
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _locationController;
  late final TextEditingController _nidController;
  String? _selectedBloodGroup;
  bool _saved = false;

  static const List<String> bloodTypeOptions = [
    'O+',
    'O-',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
  ];

  @override
  void initState() {
    super.initState();
    final p = _profileNotifier.value;
    _nameController = TextEditingController(text: p?.name ?? '');
    _phoneController = TextEditingController(text: p?.phone ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _locationController = TextEditingController(text: p?.location ?? '');
    _nidController = TextEditingController(text: p?.nid ?? '');
    final bg = p?.bloodGroup ?? '';
    _selectedBloodGroup = bg.isNotEmpty ? bg : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _locationController.dispose();
    _nidController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final current =
        _profileNotifier.value ??
            const UserProfile(
              name: '',
              phone: '',
              email: '',
              location: '',
              nid: '',
              bloodGroup: '',
              isVolunteer: false,
            );
    _profileNotifier.value = current.copyWith(
      name: _nameController.text.trim(),
      phone: _normalizeBangladeshPhone(_phoneController.text),
      email: _emailController.text.trim(),
      location: _locationController.text.trim(),
      nid: _nidController.text.trim(),
      bloodGroup: _selectedBloodGroup ?? '',
    );
    setState(() {
      _saved = true;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
    Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _saved = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'আপনার প্রোফাইল' : 'Your Profile'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: _saved
                  ? const Icon(
                Icons.check_circle,
                key: ValueKey('saved'),
                color: Colors.green,
              )
                  : TextButton(
                key: const ValueKey('save'),
                onPressed: _save,
                child: Text(
                  _isBanglaNotifier.value ? 'সংরক্ষণ করুন' : 'Save',
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: 12),
                CircleAvatar(
                  radius: 36,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person,
                    size: 40,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Profile photo change can be implemented here.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: Text(
                    _isBanglaNotifier.value
                        ? 'ছবি পরিবর্তন করুন'
                        : 'Change photo',
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    hintText: '+8801234567890',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Phone is required';
                    if (!v.startsWith('+880')) {
                      return 'Phone number must start with +880';
                    }
                    if (v.length != 14) {
                      return 'Phone number must be +880 followed by 10 digits';
                    }
                    if (!RegExp(r'^\+880\d{10}$').hasMatch(v)) {
                      return 'Invalid phone number format';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Email is required';
                    if (!RegExp(
                      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.com$',
                    ).hasMatch(v)) {
                      return 'Please enter a valid email ending with .com';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location',
                    border: OutlineInputBorder(),
                  ),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nidController,
                  decoration: const InputDecoration(
                    labelText: 'NID Number (optional)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedBloodGroup,
                  decoration: const InputDecoration(
                    labelText: 'Blood Group (optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: bloodTypeOptions
                      .map(
                        (bloodType) => DropdownMenuItem<String>(
                      value: bloodType,
                      child: Text(bloodType),
                    ),
                  )
                      .toList(),
                  onChanged: (bloodType) {
                    setState(() {
                      _selectedBloodGroup = bloodType;
                    });
                  },
                  hint: const Text('Select blood group'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 3,
                  ),
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    _isBanglaNotifier.value
                        ? 'পরিবর্তনগুলি সংরক্ষণ করুন'
                        : 'Save changes',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminHomeTab extends StatelessWidget {
  const AdminHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        const SizedBox(height: 190, child: NewsCarousel()),
        const SizedBox(height: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListView(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Admin Panel',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Admin Actions',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ActionChipButton(
                      icon: Icons.campaign_outlined,
                      label: 'Broadcast Alert',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ReporterListPage(),
                          ),
                        );
                      },
                    ),
                    _ActionChipButton(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Donation Bank',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DonationBankAdminPage(),
                          ),
                        );
                      },
                    ),
                    _ActionChipButton(
                      icon: Icons.assignment_outlined,
                      label: 'Create Tasks',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'This would let admins create tasks for volunteers.',
                            ),
                          ),
                        );
                      },
                    ),
                    _ActionChipButton(
                      icon: Icons.map_outlined,
                      label: 'View Map (mock)',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AdminHeatmapPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Post a disaster notification',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const _AdminPostComposer(),
                const SizedBox(height: 16),
                Text(
                  'Active posts',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<List<DisasterPost>>(
                  valueListenable: _postsNotifier,
                  builder: (context, posts, _) {
                    if (posts.isEmpty) {
                      return Text(
                        'No posts yet. Create one above to notify volunteers.',
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    }
                    return Column(
                      children: posts
                          .map(
                            (post) => _DisasterPostCard(
                          post: post,
                          showVolunteerButton: false,
                        ),
                      )
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class VolunteerHomeTab extends StatelessWidget {
  const VolunteerHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final panelLabel = isBangla ? 'ভলান্টিয়ার প্যানেল' : 'Volunteer Panel';
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 12),
          const SizedBox(height: 190, child: NewsCarousel()),
          const SizedBox(height: 12),
          const _ScrollingVolunteerAlertBanner(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Expanded(
                  child: SizedBox(height: 220, child: HeatmapCard()),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: SizedBox(height: 220, child: WeatherCard()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                panelLabel,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ValueListenableBuilder<List<DisasterPost>>(
              valueListenable: _postsNotifier,
              builder: (context, posts, _) {
                if (posts.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'No disaster posts yet. New calls for help will appear here.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                }
                final sorted = [...posts]
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                return Column(
                  children: sorted
                      .map(
                        (post) => _DisasterPostCard(
                      post: post,
                      showVolunteerButton: true,
                    ),
                  )
                      .toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Heatmap Card for disaster activity
class HeatmapCard extends StatelessWidget {
  const HeatmapCard({super.key});

  @override
  Widget build(BuildContext context) {
    final points = <(latlng.LatLng p, double w)>[
      (latlng.LatLng(23.8103, 90.4125), 1.0),
      (latlng.LatLng(23.8200, 90.4200), 0.7),
      (latlng.LatLng(23.8000, 90.4050), 0.5),
      (latlng.LatLng(23.8350, 90.4300), 0.9),
      (latlng.LatLng(23.7800, 90.3900), 0.6),
    ];

    Color colorFor(double w) {
      if (w >= 0.85) return const Color(0xFFEF4444).withValues(alpha: 0.45);
      if (w >= 0.65) return const Color(0xFFF97316).withValues(alpha: 0.40);
      return const Color(0xFF1E3A8A).withValues(alpha: 0.30);
    }

    return InkWell(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const FullHeatmapPage()));
      },
      borderRadius: BorderRadius.circular(16),
      child: Card(
        color: Theme.of(context).colorScheme.primary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Disaster Heatmap',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: FlutterMap(
                  options: const MapOptions(
                    initialCenter: latlng.LatLng(23.8103, 90.4125),
                    initialZoom: 10,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.flutter_application_1',
                    ),
                    CircleLayer(
                      circles: points
                          .map(
                            (e) => CircleMarker(
                          point: e.$1,
                          radius: 500,
                          useRadiusInMeter: true,
                          color: colorFor(e.$2),
                          borderStrokeWidth: 0,
                        ),
                      )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Weather Card with API integration
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key});

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  bool _loading = true;
  String? _temperature;
  String? _condition;
  String? _humidity;
  late Timer _weatherTimer;

  @override
  void initState() {
    super.initState();
    _fetchWeather();
    // Update weather every 20 minutes (1200 seconds)
    _weatherTimer = Timer.periodic(const Duration(minutes: 20), (_) {
      _fetchWeather();
    });
  }

  @override
  void dispose() {
    _weatherTimer.cancel();
    super.dispose();
  }

  Future<void> _fetchWeather() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
    });
    try {
      // Get current user location
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services disabled');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        throw Exception('Location permissions denied');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      // Fetch weather from Open-Meteo API (free, no API key required, verified source)
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=${position.latitude}&longitude=${position.longitude}&current=temperature_2m,relative_humidity_2m,weather_code&timezone=auto',
      );

      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final current = data['current'];

        if (!mounted) return;
        setState(() {
          _loading = false;
          _temperature =
          '${current['temperature_2m']?.toString().replaceAll('.0', '') ?? '--'}°C';
          _humidity = '${current['relative_humidity_2m']?.toString() ?? '--'}%';
          _condition = _getWeatherCondition(
            current['weather_code'] as int? ?? 0,
          );
        });
      } else {
        throw Exception('Failed to fetch weather');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _temperature = '--°C';
        _condition = 'Unavailable';
        _humidity = '--';
      });
    }
  }

  /// Convert WMO weather code to readable condition
  String _getWeatherCondition(int code) {
    switch (code) {
      case 0:
        return 'Clear Sky';
      case 1:
      case 2:
        return 'Partly Cloudy';
      case 3:
        return 'Overcast';
      case 45:
      case 48:
        return 'Foggy';
      case 51:
      case 53:
      case 55:
        return 'Drizzle';
      case 61:
      case 63:
      case 65:
        return 'Rainy';
      case 71:
      case 73:
      case 75:
      case 77:
        return 'Snow';
      case 80:
      case 81:
      case 82:
        return 'Rain Showers';
      case 85:
      case 86:
        return 'Snow Showers';
      case 95:
      case 96:
      case 99:
        return 'Thunderstorm';
      default:
        return 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const FullWeatherPage()));
      },
      borderRadius: BorderRadius.circular(16),
      child: Card(
        color: Theme.of(context).colorScheme.primary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Current Weather',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.refresh,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: _fetchWeather,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_loading)
                Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Temperature: $_temperature',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                    Text(
                      'Condition: $_condition',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                    Text(
                      'Humidity: $_humidity',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen Heatmap view
class FullHeatmapPage extends StatelessWidget {
  const FullHeatmapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final points = <(latlng.LatLng p, double w)>[
      (latlng.LatLng(23.8103, 90.4125), 1.0),
      (latlng.LatLng(23.8200, 90.4200), 0.7),
      (latlng.LatLng(23.8000, 90.4050), 0.5),
      (latlng.LatLng(23.8350, 90.4300), 0.9),
      (latlng.LatLng(23.7800, 90.3900), 0.6),
    ];

    Color colorFor(double w) {
      if (w >= 0.85) return const Color(0xFFEF4444).withValues(alpha: 0.45);
      if (w >= 0.65) return const Color(0xFFF97316).withValues(alpha: 0.40);
      return const Color(0xFF1E3A8A).withValues(alpha: 0.30);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'দুর্যোগ হিটম্যাপ' : 'Disaster Heatmap'),
      ),
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: latlng.LatLng(23.8103, 90.4125),
          initialZoom: 12,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.flutter_application_1',
          ),
          CircleLayer(
            circles: points
                .map(
                  (e) => CircleMarker(
                point: e.$1,
                radius: 700,
                useRadiusInMeter: true,
                color: colorFor(e.$2),
                borderStrokeWidth: 0,
              ),
            )
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// Full-screen Weather view
class FullWeatherPage extends StatefulWidget {
  const FullWeatherPage({super.key});

  @override
  State<FullWeatherPage> createState() => _FullWeatherPageState();
}

class _FullWeatherPageState extends State<FullWeatherPage> {
  bool _loading = true;
  String? _temperature;
  String? _condition;
  String? _humidity;
  String? _windSpeed;

  @override
  void initState() {
    super.initState();
    _fetchWeather();
  }

  Future<void> _fetchWeather() async {
    setState(() {
      _loading = true;
    });
    try {
      // Get current user location
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services disabled');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        throw Exception('Location permissions denied');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      // Fetch weather from Open-Meteo API with windspeed
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=${position.latitude}&longitude=${position.longitude}&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m&timezone=auto',
      );

      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final current = data['current'];

        if (!mounted) return;
        setState(() {
          _loading = false;
          _temperature =
          '${current['temperature_2m']?.toString().replaceAll('.0', '') ?? '--'}°C';
          _humidity = '${current['relative_humidity_2m']?.toString() ?? '--'}%';
          _windSpeed =
          '${current['wind_speed_10m']?.toString().replaceAll('.0', '') ?? '--'} km/h';
          _condition = _getWeatherCondition(
            current['weather_code'] as int? ?? 0,
          );
        });
      } else {
        throw Exception('Failed to fetch weather');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _temperature = '--°C';
        _condition = 'Unavailable';
        _humidity = '--';
        _windSpeed = '--';
      });
    }
  }

  /// Convert WMO weather code to readable condition
  String _getWeatherCondition(int code) {
    switch (code) {
      case 0:
        return 'Clear Sky';
      case 1:
      case 2:
        return 'Partly Cloudy';
      case 3:
        return 'Overcast';
      case 45:
      case 48:
        return 'Foggy';
      case 51:
      case 53:
      case 55:
        return 'Drizzle';
      case 61:
      case 63:
      case 65:
        return 'Rainy';
      case 71:
      case 73:
      case 75:
      case 77:
        return 'Snow';
      case 80:
      case 81:
      case 82:
        return 'Rain Showers';
      case 85:
      case 86:
        return 'Snow Showers';
      case 95:
      case 96:
      case 99:
        return 'Thunderstorm';
      default:
        return 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'বর্তমান আবহাওয়া' : 'Current Weather'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchWeather),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              Icon(
                _getWeatherIcon(_condition),
                size: 100,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                _temperature ?? '',
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _condition ?? '',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 40),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _WeatherDetailRow(
                        label: isBangla ? 'আর্দ্রতা' : 'Humidity',
                        value: _humidity ?? '',
                      ),
                      const Divider(),
                      _WeatherDetailRow(
                        label: isBangla ? 'বাতাসের গতি' : 'Wind Speed',
                        value: _windSpeed ?? '',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getWeatherIcon(String? condition) {
    final conditionLower = condition?.toLowerCase() ?? '';
    if (conditionLower.contains('clear') || conditionLower.contains('sunny')) {
      return Icons.wb_sunny;
    } else if (conditionLower.contains('cloudy') ||
        conditionLower.contains('overcast')) {
      return Icons.cloud;
    } else if (conditionLower.contains('rain')) {
      return Icons.grain;
    } else if (conditionLower.contains('drizzle')) {
      return Icons.grain;
    } else if (conditionLower.contains('snow')) {
      return Icons.ac_unit;
    } else if (conditionLower.contains('thunder') ||
        conditionLower.contains('storm')) {
      return Icons.flash_on;
    } else if (conditionLower.contains('fog')) {
      return Icons.cloud;
    } else if (conditionLower.contains('wind')) {
      return Icons.air;
    }
    return Icons.wb_sunny;
  }
}

class _WeatherDetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _WeatherDetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyLarge),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

/// Bottom nav shell for volunteer: Home, Donate, SOS, Documents, Checklist.
class VolunteerBottomNavShell extends StatefulWidget {
  final Drawer drawer;
  const VolunteerBottomNavShell({super.key, required this.drawer});

  @override
  State<VolunteerBottomNavShell> createState() =>
      _VolunteerBottomNavShellState();
}

class _VolunteerBottomNavShellState extends State<VolunteerBottomNavShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final profile = _profileNotifier.value;
    final isVolunteer = profile?.isVolunteer ?? false;
    final volunteerTitle = isVolunteer
        ? (isBangla ? 'স্বেচ্ছাসেবক' : 'Volunteer')
        : (isBangla ? 'সতর্ক থাকুন, নিরাপদ থাকুন' : 'Stay Alert Stay Safe');
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            volunteerTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        centerTitle: true,
      ),
      drawer: widget.drawer,
      body: IndexedStack(
        index: _index,
        children: const [
          VolunteerHomeTab(),
          DonatePage(),
          SOSPage(),
          DocumentsPage(),
          ChecklistPage(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        selectedItemColor: Theme.of(context).colorScheme.onPrimary,
        unselectedItemColor: Theme.of(
          context,
        ).colorScheme.onPrimary.withValues(alpha: 0.7),
        selectedIconTheme: IconThemeData(
          color: Theme.of(context).colorScheme.onPrimary,
        ),
        unselectedIconTheme: IconThemeData(
          color: Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7),
        ),
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            label: isBangla ? 'হোম' : 'Home',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.volunteer_activism_outlined),
            label: isBangla ? 'দান' : 'Donate',
          ),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.emergency, color: Colors.white, size: 28),
            ),
            label: 'SOS',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.description_outlined),
            label: isBangla ? 'নথি' : 'Documents',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.checklist_outlined),
            label: isBangla ? 'চেকলিস্ট' : 'Checklist',
          ),
        ],
      ),
    );
  }
}

class DonatePage extends StatelessWidget {
  const DonatePage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isBangla ? 'দান' : 'Donate',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              isBangla
                  ? 'দুর্যোগ ত্রাণে অবদান রাখুন। নিচের অপশন থেকে পদ্ধতি বেছে নিন।'
                  : 'Contribute to disaster relief. Choose a method below.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DonateOnlinePage()),
                );
              },
              icon: const Icon(Icons.payment),
              label: Text(isBangla ? 'অনলাইন দান' : 'Donate online'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DonateGoodsPage()),
                );
              },
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(isBangla ? 'জিনিসপত্র দান' : 'Donate goods'),
            ),
          ],
        ),
      ),
    );
  }
}

class DonateOnlinePage extends StatelessWidget {
  const DonateOnlinePage({super.key});

  static const String _adminName = 'Brittic Roy Brinto';
  static const String _accountNumber = '011001100111';

  void _showAccountDialog(BuildContext context, String method) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          _isBanglaNotifier.value
              ? '$method পেমেন্ট বিবরণ'
              : '$method payment details',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Admin Name: $_adminName'),
            SizedBox(height: 4),
            Text('Account Number: $_accountNumber'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isBanglaNotifier.value ? 'অনলাইনে দান করুন' : 'Donate Online',
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose a payment method:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _showAccountDialog(context, 'bKash'),
                icon: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2127A),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Center(
                    child: Text(
                      '৳',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                label: const Text('bKash'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _showAccountDialog(context, 'Nagad'),
                icon: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0066CC),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Center(
                    child: Text(
                      'N',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                label: const Text('Nagad'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _showAccountDialog(context, 'Rocket'),
                icon: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEA4335),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Center(
                    child: Text('🚀', style: TextStyle(fontSize: 12)),
                  ),
                ),
                label: const Text('Rocket'),
              ),
              const SizedBox(height: 24),
              Text(
                _isBanglaNotifier.value
                    ? 'আপনার পছন্দের পেমেন্ট অ্যাপে উপরের বিবরণ ব্যবহার করুন।'
                    : 'Use the above details in your preferred payment app.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DonateGoodsPage extends StatelessWidget {
  const DonateGoodsPage({super.key});

  static const String _adminName = 'Brittic Roy Brinto';
  static const String _adminPhone = '011001100111';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isBanglaNotifier.value ? 'পণ্য দান করুন' : 'Donate Goods'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isBanglaNotifier.value
                    ? 'পণ্য দান করতে অ্যাডমিনের সাথে যোগাযোগ করুন:'
                    : 'Contact the admin to donate goods:',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),
              Text('Admin Name: $_adminName'),
              const SizedBox(height: 4),
              Text('Admin Phone Number: $_adminPhone'),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => unawaited(_callNumber(_adminPhone)),
                icon: const Icon(Icons.phone),
                label: Text(
                  _isBanglaNotifier.value ? 'অ্যাডমিনকে কল করুন' : 'Call Admin',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SOSPage extends StatelessWidget {
  const SOSPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emergency,
                    color: Colors.red,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  isBangla ? 'জরুরি বিকল্প' : 'Emergency options',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 32),
            _EmergencyActionTile(
              icon: Icons.local_police_outlined,
              color: Colors.redAccent,
              title: isBangla ? 'পুলিশ কল করুন (999)' : 'Call Police (999)',
              subtitle: isBangla
                  ? 'তাৎক্ষণিক বিপদ, অপরাধ বা নিরাপত্তা ঝুঁকিতে ব্যবহার করুন।'
                  : 'Use for immediate danger, crime or safety risks.',
              onTap: () => unawaited(_callNumber('999')),
            ),
            const SizedBox(height: 16),
            _EmergencyActionTile(
              icon: Icons.group_outlined,
              color: Colors.deepOrange,
              title: isBangla
                  ? 'ফ্রেন্ড / আত্মীয়কে কল করুন'
                  : 'Call Friend / Relative',
              subtitle: isBangla
                  ? 'দ্রুত সাহায্য বা যোগাযোগের জন্য।'
                  : 'Call someone you trust for quick help.',
              onTap: () async {
                await _showFriendCallFlow(context, isBangla: isBangla);
              },
            ),
            const SizedBox(height: 16),
            _EmergencyActionTile(
              icon: Icons.local_hospital_outlined,
              color: Colors.purple,
              title: isBangla
                  ? 'হাসপাতাল / এম্বুলেন্স কল করুন'
                  : 'Call Hospital / Ambulance',
              subtitle: isBangla
                  ? 'শারীরিক আঘাত বা স্বাস্থ্য জরুরি অবস্থায়।'
                  : 'For injury or medical emergencies.',
              onTap: () => unawaited(_callNumber('16263')),
            ),
          ],
        ),
      ),
    );
  }

  String _currentUserIdForFriendPrefs() {
    final p = _profileNotifier.value;
    final email = p?.email.trim() ?? '';
    if (email.isNotEmpty) return email.toLowerCase();
    final phone = p?.phone.trim() ?? '';
    if (phone.isNotEmpty) return phone;
    return 'anonymous';
  }

  Future<void> _showFriendCallFlow(
      BuildContext context, {
        required bool isBangla,
      }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${_kPrefsFriendPhone}_${_currentUserIdForFriendPrefs()}';
    final savedFriend = prefs.getString(key) ?? '';

    if (!context.mounted) return;
    if (savedFriend.trim().isNotEmpty) {
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(isBangla ? 'ফ্রেন্ড নম্বর' : 'Friend number'),
          content: Text(
            isBangla
                ? 'সেভ করা নম্বর: ${savedFriend.trim()}'
                : 'Saved number: ${savedFriend.trim()}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'edit'),
              child: Text(isBangla ? 'এডিট' : 'Edit'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'call'),
              child: Text(isBangla ? 'কল' : 'Call'),
            ),
          ],
        ),
      );
      if (action == 'call') {
        await _callNumber(savedFriend.trim());
        return;
      }
      // If edit, continue to input dialog below.
    }
    if (!context.mounted) return;
    final controller = TextEditingController();
    if (savedFriend.trim().isNotEmpty) {
      controller.text = savedFriend.trim();
    }
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isBangla ? 'ফ্রেন্ড নম্বর সেভ করুন' : 'Save friend number'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: isBangla ? 'ফোন নম্বর' : 'Phone number',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isBangla ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(isBangla ? 'সেভ' : 'Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    final num = (saved ?? '').trim();
    if (num.isEmpty) return;
    await prefs.setString(key, num);
    await _callNumber(num);
  }
}

class _EmergencyActionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _EmergencyActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  List<Document> _docs(bool isBangla) => [
    Document(
      id: 'flood',
      titleEn: 'Flood',
      titleBn: 'বন্যা',
      bodyEn:
      '## Safety precautions\n- Move to higher ground\n- Turn off electricity and gas\n- Avoid flood water\n\n## What to do\n- Go to the nearest shelter\n- Keep drinking water and dry food\n- Call emergency contacts if needed',
      bodyBn:
      '## নিরাপত্তা সতর্কতা\n- উঁচু স্থানে যান\n- বিদ্যুৎ ও গ্যাস বন্ধ করুন\n- বন্যার পানিতে নামবেন না\n\n## করণীয়\n- নিকটবর্তী আশ্রয়কেন্দ্রে যান\n- পানীয় জল ও শুকনো খাবার রাখুন\n- প্রয়োজনে জরুরি নম্বরে কল করুন',
    ),
    Document(
      id: 'earthquake',
      titleEn: 'Earthquake',
      titleBn: 'ভূমিকম্প',
      bodyEn:
      '## Safety precautions\n- Drop, Cover, Hold On\n- Stay away from windows\n\n## What to do\n- After shaking stops, move to open area\n- Check for injuries and hazards',
      bodyBn:
      '## নিরাপত্তা সতর্কতা\n- ড্রপ, কভার, হোল্ড অন\n- জানালা থেকে দূরে থাকুন\n\n## করণীয়\n- কম্পন থামলে খোলা জায়গায় যান\n- আঘাত ও ঝুঁকি পরীক্ষা করুন',
    ),
    Document(
      id: 'cyclone',
      titleEn: 'Cyclone',
      titleBn: 'ঘূর্ণিঝড়',
      bodyEn:
      '## Safety precautions\n- Stay indoors and secure doors/windows\n- Keep charged power bank and flashlight\n\n## What to do\n- Follow evacuation orders\n- Avoid coastal areas',
      bodyBn:
      '## নিরাপত্তা সতর্কতা\n- ঘরের ভিতরে থাকুন, দরজা-জানালা শক্ত করুন\n- পাওয়ার ব্যাংক ও টর্চ চার্জ রাখুন\n\n## করণীয়\n- সরিয়ে নেওয়ার নির্দেশ মানুন\n- উপকূলীয় এলাকা এড়িয়ে চলুন',
    ),
    Document(
      id: 'fire',
      titleEn: 'Fire',
      titleBn: 'অগ্নিকাণ্ড',
      bodyEn:
      '## Safety precautions\n- Know exits and avoid smoke\n- Do not use elevators\n\n## What to do\n- Call emergency services\n- Stop, drop, and roll if clothes catch fire',
      bodyBn:
      '## নিরাপত্তা সতর্কতা\n- বের হওয়ার পথ জানুন এবং ধোঁয়া এড়িয়ে চলুন\n- লিফট ব্যবহার করবেন না\n\n## করণীয়\n- জরুরি সেবায় কল করুন\n- কাপড়ে আগুন লাগলে স্টপ, ড্রপ, রোল করুন',
    ),
    Document(
      id: 'landslide',
      titleEn: 'Landslide',
      titleBn: 'ভূমিধস',
      bodyEn:
      '## Safety precautions\n- Watch for cracks and unusual sounds\n- Avoid steep slopes in heavy rain\n\n## What to do\n- Evacuate immediately if warned\n- Move away from the path of debris',
      bodyBn:
      '## নিরাপত্তা সতর্কতা\n- ফাটল বা অস্বাভাবিক শব্দ লক্ষ করুন\n- ভারী বৃষ্টিতে খাড়া ঢাল এড়িয়ে চলুন\n\n## করণীয়\n- সতর্কতা পেলে দ্রুত সরিয়ে যান\n- মাটির ধ্বংসাবশেষের পথ থেকে দূরে থাকুন',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final docs = _docs(isBangla);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            isBangla ? 'দুর্যোগ সংক্রান্ত নথি' : 'Disaster documents',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            isBangla ? 'একটি নথি নির্বাচন করুন।' : 'Tap a document to read.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 16),
          ...docs.map(
                (d) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: _buildIconForDoc(context, d.id),
                title: Text(
                  isBangla ? d.titleBn : d.titleEn,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  isBangla ? 'পড়তে ট্যাপ করুন' : 'Tap to read',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DocumentDetailPage(doc: d),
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

Widget _buildIconForDoc(BuildContext context, String id) {
  late final Color bg;
  late final Color fg;
  switch (id) {
    case 'flood':
      bg = Colors.blue.shade50;
      fg = Colors.blue.shade700;
      break;
    case 'earthquake':
      bg = Colors.brown.shade50;
      fg = Colors.brown.shade600;
      break;
    case 'fire':
      bg = Colors.red.shade50;
      fg = Colors.red.shade600;
      break;
    case 'cyclone':
      bg = Colors.purple.shade50;
      fg = Colors.purple.shade700;
      break;
    default:
      bg = Theme.of(context).colorScheme.primaryContainer;
      fg = Theme.of(context).colorScheme.primary;
  }
  return CircleAvatar(
    backgroundColor: bg,
    child: Icon(_iconForDoc(id), color: fg),
  );
}

class Document {
  final String id;
  final String titleEn;
  final String titleBn;
  final String bodyEn;
  final String bodyBn;

  const Document({
    required this.id,
    required this.titleEn,
    required this.titleBn,
    required this.bodyEn,
    required this.bodyBn,
  });
}

IconData _iconForDoc(String id) {
  switch (id) {
    case 'flood':
      return Icons.water_drop_outlined;
    case 'earthquake':
      return Icons.vibration_outlined;
    case 'cyclone':
      return Icons.air_outlined;
    case 'fire':
      return Icons.local_fire_department_outlined;
    case 'landslide':
      return Icons.landscape_outlined;
    default:
      return Icons.menu_book_outlined;
  }
}

class _MarkdownLikeDocumentBody extends StatelessWidget {
  final String text;
  const _MarkdownLikeDocumentBody({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = text.split('\n');
    final spans = <InlineSpan>[];

    for (final line in lines) {
      if (line.startsWith('## ')) {
        final raw = line.substring(3).trim();
        final isPrecautions =
            raw.toLowerCase().contains('precautions') ||
                raw.contains('নিরাপত্তা সতর্কতা');
        final isWhatToDo =
            raw.toLowerCase().contains('what to do') || raw.contains('করণীয়');
        String prefix = '';
        if (isPrecautions) {
          prefix = '⚠ ';
        } else if (isWhatToDo) {
          prefix = '✅ ';
        }
        spans.add(
          TextSpan(
            text: '$prefix$raw\n',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
        );
      } else if (line.startsWith('- ')) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• '),
                  Expanded(
                    child: Text(
                      line.substring(2),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: '$line\n', style: theme.textTheme.bodyLarge));
      }
    }

    return RichText(text: TextSpan(children: spans));
  }
}

class DocumentDetailPage extends StatelessWidget {
  final Document doc;
  const DocumentDetailPage({super.key, required this.doc});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final title = isBangla ? doc.titleBn : doc.titleEn;
    final body = isBangla ? doc.bodyBn : doc.bodyEn;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: _MarkdownLikeDocumentBody(text: body),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChecklistPage extends StatefulWidget {
  const ChecklistPage({super.key});

  @override
  State<ChecklistPage> createState() => _ChecklistPageState();
}

class _ChecklistPageState extends State<ChecklistPage> {
  static const String _kPrefsChecklist = 'checklist_v1';
  final List<Map<String, dynamic>> _items = [];
  final TextEditingController _controller = TextEditingController();
  bool _seededDefaults = false;

  @override
  void initState() {
    super.initState();
    _loadChecklist();
  }

  Future<void> _loadChecklist() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_kPrefsChecklist);
    if (json != null) {
      final list = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
      setState(() {
        _items.clear();
        _items.addAll(list);
        _seededDefaults = true;
      });
      return;
    }

    if (_seededDefaults) return;
    final defaults = [
      'Drinking water',
      'First aid kit',
      'Flashlight',
      'Power bank',
      'Dry food',
      'Emergency contact list',
      'Basic medicines',
    ];
    setState(() {
      _items.clear();
      _items.addAll(
        defaults
            .map(
              (label) => {
            'id': DateTime.now().microsecondsSinceEpoch.toString(),
            'label': label,
            'done': false,
          },
        )
            .toList(),
      );
      _seededDefaults = true;
    });
    await _saveChecklist();
  }

  Future<void> _saveChecklist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefsChecklist, jsonEncode(_items));
  }

  void _add(String label) {
    if (label.trim().isEmpty) return;
    setState(() {
      _items.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'label': label.trim(),
        'done': false,
      });
      _saveChecklist();
    });
    _controller.clear();
  }

  void _toggle(int index) {
    setState(() {
      _items[index]['done'] = !(_items[index]['done'] as bool);
      _saveChecklist();
    });
  }

  void _remove(int index) {
    setState(() {
      _items.removeAt(index);
      _saveChecklist();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isBangla
                  ? 'দুর্যোগ প্রস্তুতি চেকলিস্ট'
                  : 'Disaster preparedness checklist',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: isBangla ? 'আইটেম যোগ করুন' : 'Add item',
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _add,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _add(_controller.text),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: _items.length,
                itemBuilder: (context, i) {
                  final done = _items[i]['done'] as bool;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Checkbox(value: done, onChanged: (_) => _toggle(i)),
                          Expanded(
                            child: Text(
                              _items[i]['label'] as String,
                              style: TextStyle(
                                decoration: done
                                    ? TextDecoration.lineThrough
                                    : null,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => _remove(i),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Auto‑sliding, swipeable news carousel.
class NewsCarousel extends StatefulWidget {
  const NewsCarousel({super.key});

  @override
  State<NewsCarousel> createState() => _NewsCarouselState();
}

class _NewsCarouselState extends State<NewsCarousel> {
  late final PageController _pageController;
  int _currentIndex = 0;
  int _itemCount = 0;
  static const _autoSlideDuration = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.9);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAutoSlide();
    });
  }

  void _startAutoSlide() async {
    while (mounted) {
      await Future.delayed(_autoSlideDuration);
      if (!mounted) return;
      if (_itemCount <= 1) {
        continue;
      }
      final nextIndex = (_currentIndex + 1) % _itemCount;
      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<DisasterPost>>(
      valueListenable: _postsNotifier,
      builder: (context, posts, _) {
        if (posts.isEmpty) {
          _itemCount = 0;
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.redAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No disaster posts yet. New alerts from admins will appear here.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final sorted = [...posts]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final latest = sorted.take(4).toList();
        _itemCount = latest.length;

        return Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                itemCount: latest.length,
                itemBuilder: (context, index) {
                  final post = latest[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => NewsDetailPage(post: post),
                          ),
                        );
                      },
                      child: Hero(
                        tag: post.id,
                        child: Card(
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  post.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  post.body,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const Spacer(),
                                Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Tap to read more',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(color: Colors.redAccent),
                                    ),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 14,
                                      color: Colors.redAccent,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                latest.length,
                    (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentIndex == index ? 18 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _currentIndex == index
                        ? Colors.redAccent
                        : Colors.redAccent.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class NewsDetailPage extends StatelessWidget {
  final DisasterPost post;

  const NewsDetailPage({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final profileLocation = _profileNotifier.value?.location.trim() ?? '';
    final locationLabel = profileLocation.isEmpty
        ? (isBangla ? 'লোকেশন: জানা নেই' : 'Location: Unknown')
        : (isBangla
        ? 'লোকেশন: $profileLocation'
        : 'Location: $profileLocation');
    final formattedDate =
        '${_dateFormatter.format(post.createdAt)}  ${_timeFormatter.format(post.createdAt)}';
    final timeLabel = isBangla
        ? 'তারিখ ও সময়: $formattedDate'
        : 'Date & Time: $formattedDate';

    return Scaffold(
      appBar: AppBar(title: Text(isBangla ? 'খবর বিস্তারিত' : 'News Details')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Title section
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Hero(
                  tag: post.id,
                  child: Material(
                    color: Colors.transparent,
                    child: Text(
                      post.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Location and time section
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            locationLabel,
                            style: Theme.of(
                              context,
                            ).textTheme.bodyLarge?.copyWith(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.access_time, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            timeLabel,
                            style: Theme.of(
                              context,
                            ).textTheme.bodyLarge?.copyWith(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Body section
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  post.body,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontSize: 17, height: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.9),
                Theme.of(context).colorScheme.secondary.withValues(alpha: 0.9),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _notificationsEnabled = true;
  bool _vibrationEnabled = true;
  // Language: false = English, true = Bangla.
  bool _bangla = false;

  @override
  Widget build(BuildContext context) {
    _bangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(title: Text(_bangla ? 'সেটিংস' : 'Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.language),
            title: Text(_bangla ? 'ভাষা: বাংলা' : 'Language: English'),
            subtitle: Text(
              _bangla
                  ? 'ইংরেজি/বাংলা পরিবর্তন করুন'
                  : 'Switch between Bangla and English',
            ),
            value: _bangla,
            onChanged: (value) {
              setState(() {
                _bangla = value;
                _isBanglaNotifier.value = value;
              });
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: Text(_bangla ? 'ডার্ক থিম' : 'Dark theme'),
            trailing: ValueListenableBuilder<ThemeMode>(
              valueListenable: _themeModeNotifier,
              builder: (context, mode, _) {
                return Switch(
                  value: mode == ThemeMode.dark,
                  onChanged: (value) {
                    _themeModeNotifier.value = value
                        ? ThemeMode.dark
                        : ThemeMode.light;
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(
              _bangla ? 'জরুরি নোটিফিকেশন' : 'Emergency notifications',
            ),
            value: _notificationsEnabled,
            onChanged: (value) {
              setState(() {
                _notificationsEnabled = value;
              });
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration),
            title: Text(_bangla ? 'কম্পন এলার্ট' : 'Vibration alerts'),
            value: _vibrationEnabled,
            onChanged: (value) {
              setState(() {
                _vibrationEnabled = value;
              });
            },
          ),
        ],
      ),
    );
  }
}

/// Admin-only: reporter table for broadcast alerts.
class ReporterListPage extends StatefulWidget {
  const ReporterListPage({super.key});

  @override
  State<ReporterListPage> createState() => _ReporterListPageState();
}

class _ReporterListPageState extends State<ReporterListPage> {
  @override
  void initState() {
    super.initState();
    _ensureReporterListIsListOfMaps();
  }

  Future<void> _ensureReporterListIsListOfMaps() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_kPrefsReporters);
    if (json == null || json.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(json);
      if (decoded is List && decoded.isNotEmpty && decoded.first is String) {
        // Old corrupted format: reset to empty list to avoid crashes.
        await prefs.remove(_kPrefsReporters);
        _reportersNotifier.value = <Reporter>[];
      }
    } catch (_) {
      // If parsing fails, reset as well.
      await prefs.remove(_kPrefsReporters);
      _reportersNotifier.value = <Reporter>[];
    }
  }

  Future<void> _openAddReporter() async {
    final nameController = TextEditingController();
    final orgController = TextEditingController();
    final contactController = TextEditingController();

    final shouldAdd = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add reporter'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: "Reporter Name",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: orgController,
                decoration: const InputDecoration(
                  labelText: 'Media Organization',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contactController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Number',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    final name = nameController.text.trim();
    final org = orgController.text.trim();
    final contact = contactController.text.trim();
    nameController.dispose();
    orgController.dispose();
    contactController.dispose();

    if (shouldAdd != true) return;
    if (name.isEmpty || org.isEmpty || contact.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBanglaNotifier.value
                ? 'সমস্ত ক্ষেত্র পূরণ করুন।'
                : 'Please fill in all fields.',
          ),
        ),
      );
      return;
    }

    final r = Reporter(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      mediaOrganization: org,
      contactNumber: contact,
    );
    _reportersNotifier.value = [..._reportersNotifier.value, r];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Broadcast Alert – Reporters')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<List<Reporter>>(
          valueListenable: _reportersNotifier,
          builder: (context, list, _) {
            if (list.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.table_chart_outlined,
                      size: 64,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No reporters yet. Tap + to add.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              );
            }

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Reporter Name')),
                  DataColumn(label: Text('Media Organization')),
                  DataColumn(label: Text('Contact Number')),
                  DataColumn(label: Text('')),
                ],
                rows: list
                    .asMap()
                    .entries
                    .map(
                      (e) => DataRow(
                    cells: [
                      DataCell(Text(e.value.name)),
                      DataCell(Text(e.value.mediaOrganization)),
                      DataCell(Text(e.value.contactNumber)),
                      DataCell(
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            final newList = [...list]..removeAt(e.key);
                            _reportersNotifier.value = newList;
                          },
                        ),
                      ),
                    ],
                  ),
                )
                    .toList(),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddReporter,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _VolunteerRegistrationDialog extends StatefulWidget {
  const _VolunteerRegistrationDialog();

  @override
  State<_VolunteerRegistrationDialog> createState() =>
      _VolunteerRegistrationDialogState();
}

class _VolunteerRegistrationDialogState
    extends State<_VolunteerRegistrationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nidController;
  String? _selectedBloodGroup;

  static const List<String> bloodTypeOptions = [
    'O+',
    'O-',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
  ];

  @override
  void initState() {
    super.initState();
    final p = _profileNotifier.value;
    _nidController = TextEditingController(text: p?.nid ?? '');
    final bg = p?.bloodGroup ?? '';
    _selectedBloodGroup = bg.isNotEmpty ? bg : null;
  }

  @override
  void dispose() {
    _nidController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final current =
        _profileNotifier.value ??
            const UserProfile(
              name: '',
              phone: '',
              email: '',
              location: '',
              nid: '',
              bloodGroup: '',
              isVolunteer: false,
            );
    _profileNotifier.value = current.copyWith(
      nid: _nidController.text.trim(),
      bloodGroup: _selectedBloodGroup ?? '',
      isVolunteer: true,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isBanglaNotifier.value
              ? 'আপনি এখন একজন স্বেচ্ছাসেবক হিসাবে নিবন্ধিত।'
              : 'You are now registered as a volunteer.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return AlertDialog(
      title: Text(isBangla ? 'স্বেচ্ছাসেবক নিবন্ধন' : 'Volunteer registration'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nidController,
                decoration: InputDecoration(
                  labelText: isBangla ? 'এনআইডি নম্বর' : 'NID number',
                  border: const OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) {
                    return isBangla
                        ? 'এনআইডি নম্বর আবশ্যক'
                        : 'NID number is required';
                  }
                  if (v.length < 6) {
                    return isBangla
                        ? 'সঠিক এনআইডি নম্বর দিন'
                        : 'Please enter a valid NID';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedBloodGroup,
                decoration: InputDecoration(
                  labelText: isBangla ? 'রক্তের গ্রুপ' : 'Blood group',
                  border: const OutlineInputBorder(),
                ),
                items: bloodTypeOptions
                    .map(
                      (bloodType) => DropdownMenuItem<String>(
                    value: bloodType,
                    child: Text(bloodType),
                  ),
                )
                    .toList(),
                onChanged: (bloodType) {
                  setState(() {
                    _selectedBloodGroup = bloodType;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return isBangla
                        ? 'রক্তের গ্রুপ আবশ্যক'
                        : 'Blood group is required';
                  }
                  return null;
                },
                hint: Text(
                  isBangla
                      ? 'রক্তের গ্রুপ নির্বাচন করুন'
                      : 'Select blood group',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(isBangla ? 'বাতিল' : 'Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isBangla ? 'নিবন্ধন করুন' : 'Register'),
        ),
      ],
    );
  }
}

class DonationBankAdminPage extends StatelessWidget {
  const DonationBankAdminPage({super.key});

  Future<void> _adjustRemainingFund(
      BuildContext context, {
        required bool add,
      }) async {
    final controller = TextEditingController();
    final delta = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(add ? 'Add money' : 'Subtract money'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Amount (BDT)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(controller.text.trim());
              Navigator.pop(context, v);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (delta == null || delta <= 0) return;

    final current = _donationRemainingFundNotifier.value;
    final next = add ? (current + delta) : (current - delta);
    _donationRemainingFundNotifier.value = next < 0 ? 0 : next;
  }

  void _openEntryDialog(BuildContext context, {DonationBankEntry? existing}) {
    final typeController = TextEditingController(
      text: existing?.type == 'goods' ? 'goods' : 'money',
    );
    final amountController = TextEditingController(
      text: existing?.amountOrItems ?? '',
    );
    final noteController = TextEditingController(text: existing?.note ?? '');

    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add donation entry' : 'Edit donation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: typeController.text,
                decoration: const InputDecoration(
                  labelText: 'Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'money', child: Text('Money')),
                  DropdownMenuItem(
                    value: 'goods',
                    child: Text('Goods / materials'),
                  ),
                ],
                onChanged: (v) {
                  typeController.text = v ?? 'money';
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                decoration: InputDecoration(
                  labelText: typeController.text == 'money'
                      ? 'Amount (BDT)'
                      : 'Items',
                  border: const OutlineInputBorder(),
                ),
                keyboardType: typeController.text == 'money'
                    ? TextInputType.number
                    : TextInputType.text,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Note (where used / received from)',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    ).then((shouldSave) {
      if (shouldSave != true) return;
      final type = typeController.text;
      final amount = amountController.text.trim();
      final note = noteController.text.trim();
      if (amount.isEmpty) return;

      final list = _donationBankNotifier.value;
      if (existing == null) {
        final entry = DonationBankEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          type: type,
          amountOrItems: amount,
          note: note,
        );
        _donationBankNotifier.value = [...list, entry];
      } else {
        final index = list.indexWhere((e) => e.id == existing.id);
        if (index == -1) return;
        final updated = existing.copyWith(
          type: type,
          amountOrItems: amount,
          note: note,
        );
        final newList = [...list];
        newList[index] = updated;
        _donationBankNotifier.value = newList;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(title: Text(isBangla ? 'ডোনেশন ব্যাংক' : 'Donation Bank')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: _donationRemainingFundNotifier,
              builder: (context, amount, _) {
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final controller = TextEditingController(
                      text: amount.toString(),
                    );
                    final newAmount = await showDialog<int>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(
                          isBangla ? 'ফান্ড আপডেট করুন' : 'Update Fund',
                        ),
                        content: TextField(
                          controller: controller,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isBangla
                                ? 'নতুন ফান্ডের পরিমাণ (BDT)'
                                : 'New fund amount (BDT)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(isBangla ? 'বাতিল' : 'Cancel'),
                          ),
                          FilledButton(
                            onPressed: () {
                              final v = int.tryParse(controller.text.trim());
                              Navigator.pop(context, v);
                            },
                            child: Text(
                              isBangla ? 'আপডেট ফান্ড' : 'Update Fund',
                            ),
                          ),
                        ],
                      ),
                    );
                    controller.dispose();
                    if (newAmount != null && newAmount >= 0) {
                      _donationRemainingFundNotifier.value = newAmount;
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(
                          blurRadius: 10,
                          color: Color(0x14000000),
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isBangla
                                ? 'বাকি ফান্ড: $amount BDT'
                                : 'Remaining Fund: $amount BDT',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: isBangla ? 'যোগ করুন' : 'Add',
                          onPressed: () => unawaited(
                            _adjustRemainingFund(context, add: true),
                          ),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                        IconButton(
                          tooltip: isBangla ? 'কম করুন' : 'Subtract',
                          onPressed: () => unawaited(
                            _adjustRemainingFund(context, add: false),
                          ),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ValueListenableBuilder<List<DonationBankEntry>>(
                valueListenable: _donationBankNotifier,
                builder: (context, list, _) {
                  if (list.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isBangla
                                ? 'কোনো ডোনেশন এন্ট্রি নেই। নিচের + বাটন চাপুন।'
                                : 'No donation entries yet. Use the + button below.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final e = list[i];
                      final isMoney = e.type == 'money';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isMoney
                                ? Colors.green.shade50
                                : Colors.blue.shade50,
                            child: Icon(
                              isMoney
                                  ? Icons.currency_exchange_outlined
                                  : Icons.inventory_2_outlined,
                              color: isMoney ? Colors.green : Colors.blue,
                            ),
                          ),
                          title: Text(
                            isMoney
                                ? (isBangla
                                ? 'টাকা: ${e.amountOrItems}'
                                : 'Money: ${e.amountOrItems}')
                                : (isBangla
                                ? 'জিনিসপত্র: ${e.amountOrItems}'
                                : 'Goods / items: ${e.amountOrItems}'),
                          ),
                          subtitle: e.note.isEmpty
                              ? null
                              : Text(
                            e.note,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () =>
                                    _openEntryDialog(context, existing: e),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  final newList = [...list]..removeAt(i);
                                  _donationBankNotifier.value = newList;
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEntryDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class TutorialVideosPage extends StatelessWidget {
  const TutorialVideosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'টিউটোরিয়াল ভিডিও' : 'Tutorial videos'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            children: _builtInTutorials
                .map(
                  (t) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 10,
                      color: Color(0x14000000),
                      offset: Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isBangla
                          ? 'দুর্যোগ: ${t.title}'
                          : 'Disaster: ${t.title}',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () {
                        final uri = Uri.tryParse(t.url);
                        if (uri != null) {
                          unawaited(launchUrl(uri));
                        }
                      },
                      child: Text(
                        t.url,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
                .toList(),
          ),
        ),
      ),
    );
  }
}

class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key});

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class ManualLocationInputPage extends StatefulWidget {
  const ManualLocationInputPage({super.key});

  @override
  State<ManualLocationInputPage> createState() =>
      _ManualLocationInputPageState();
}

class _ManualLocationInputPageState extends State<ManualLocationInputPage> {
  final TextEditingController _locationController = TextEditingController();

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  void _save() {
    final location = _locationController.text.trim();
    if (location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBanglaNotifier.value
                ? 'অবস্থান প্রবেশ করুন।'
                : 'Please enter a location.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(location);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isBanglaNotifier.value
              ? 'অবস্থান সফলভাবে সংরক্ষিত হয়েছে।'
              : 'Location saved successfully.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    return Scaffold(
      appBar: AppBar(title: Text(isBangla ? 'লোকেশন ইনপুট' : 'Enter Location')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _locationController,
                decoration: InputDecoration(
                  labelText: isBangla
                      ? 'আপনার লোকেশন লিখুন (জেলা / এলাকা / গ্রাম)'
                      : 'Enter your location (District / Area / Village)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(isBangla ? 'লোকেশন সেভ করুন' : 'Save Location'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminHeatmapPage extends StatelessWidget {
  const AdminHeatmapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final points = <(latlng.LatLng p, double w)>[
      (latlng.LatLng(23.8103, 90.4125), 1.0),
      (latlng.LatLng(23.8200, 90.4200), 0.7),
      (latlng.LatLng(23.8000, 90.4050), 0.5),
      (latlng.LatLng(23.8350, 90.4300), 0.9),
      (latlng.LatLng(23.7800, 90.3900), 0.6),
    ];

    Color colorFor(double w) {
      if (w >= 0.85) return const Color(0xFFEF4444).withValues(alpha: 0.45);
      if (w >= 0.65) return const Color(0xFFF97316).withValues(alpha: 0.40);
      return const Color(0xFF1E3A8A).withValues(alpha: 0.30);
    }

    return Scaffold(
      appBar: AppBar(title: Text(isBangla ? 'হিটম্যাপ' : 'Heatmap')),
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: latlng.LatLng(23.8103, 90.4125),
          initialZoom: 12,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.flutter_application_1',
          ),
          CircleLayer(
            circles: points
                .map(
                  (e) => CircleMarker(
                point: e.$1,
                radius: 700,
                useRadiusInMeter: true,
                color: colorFor(e.$2),
                borderStrokeWidth: 0,
              ),
            )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MapPickerPageState extends State<MapPickerPage> {
  Position? _position;
  latlng.LatLng? _selected;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchLocation();
  }

  Future<void> _fetchLocation() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _error = 'Location services are disabled on this device.';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        setState(() {
          _error = 'Location permissions are denied.';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      setState(() {
        _position = pos;
        _selected = latlng.LatLng(pos.latitude, pos.longitude);
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to get current location.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _useThisLocation() {
    final sel = _selected;
    if (sel == null) return;
    Navigator.of(context).pop(
      '${sel.latitude.toStringAsFixed(6)}, ${sel.longitude.toStringAsFixed(6)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _isBanglaNotifier.value;
    final defaultCenter = latlng.LatLng(23.8103, 90.4125); // Dhaka as fallback
    final center =
        _selected ??
            (_position != null
                ? latlng.LatLng(_position!.latitude, _position!.longitude)
                : defaultCenter);

    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'লোকেশন নির্বাচন করুন' : 'Select location'),
        actions: [
          TextButton(
            onPressed: _selected == null ? null : _useThisLocation,
            child: Text(isBangla ? 'সম্পন্ন' : 'Done'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_loading)
            LinearProgressIndicator(
              minHeight: 3,
              color: Theme.of(context).colorScheme.primary,
            ),
          if (_error != null)
            Material(
              color: Theme.of(
                context,
              ).colorScheme.error.withValues(alpha: 0.08),
              child: ListTile(
                leading: Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  _error!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _fetchLocation,
                ),
              ),
            ),
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 13,
                onTap: (_, point) {
                  setState(() {
                    _selected = point;
                  });
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.flutter_application_1',
                ),
                if (_selected != null) ...[
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: _selected!,
                        radius: 80,
                        useRadiusInMeter: true,
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderColor: Colors.redAccent.withValues(alpha: 0.5),
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _selected!,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_on,
                          size: 40,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _selected != null
                      ? 'Lat: ${_selected!.latitude.toStringAsFixed(6)}, '
                      'Lng: ${_selected!.longitude.toStringAsFixed(6)}'
                      : (isBangla
                      ? 'ম্যাপে ট্যাপ করে লোকেশন নির্বাচন করুন।'
                      : 'Tap on the map to select your location.'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: _fetchLocation,
                      icon: const Icon(Icons.my_location),
                      label: Text(isBangla ? 'বর্তমান লোকেশন' : 'Use GPS'),
                    ),
                    FilledButton.icon(
                      onPressed: _selected == null ? null : _useThisLocation,
                      icon: const Icon(Icons.check),
                      label: Text(
                        isBangla ? 'এই লোকেশন নিন' : 'Use this location',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrollingVolunteerAlertBanner extends StatefulWidget {
  const _ScrollingVolunteerAlertBanner();

  @override
  State<_ScrollingVolunteerAlertBanner> createState() =>
      _ScrollingVolunteerAlertBannerState();
}

class _ScrollingVolunteerAlertBannerState
    extends State<_ScrollingVolunteerAlertBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  static const String _message =
      'যেকোনো দুর্যোগ সম্পর্কে তথ্য পেতে ১০৯০ ডায়াল করুন (Toll-Free)';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      // Slightly faster than before.
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 36,
        width: double.infinity,
        color: Colors.green,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final x = (1 - (t * 2)) * w; // from +w to -w
                return Stack(
                  children: [
                    Positioned(
                      left: x,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Text(
                          _message,
                          style: const TextStyle(
                            color: Color(0xFFFFFDD0), // cream
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: x + w + 40,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Text(
                          _message,
                          style: const TextStyle(
                            color: Color(0xFFFFFDD0),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _AdminPostComposer extends StatefulWidget {
  const _AdminPostComposer();

  @override
  State<_AdminPostComposer> createState() => _AdminPostComposerState();
}

class _AdminPostComposerState extends State<_AdminPostComposer> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final newPost = DisasterPost(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      body: _bodyController.text.trim(),
      location: _locationController.text.trim(),
      createdAt: DateTime.now(),
      responderIds: <String>{},
    );
    final current = _postsNotifier.value;
    _postsNotifier.value = [...current, newPost];

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Disaster post created and sent to volunteers.'),
      ),
    );

    _formKey.currentState?.reset();
    _titleController.clear();
    _bodyController.clear();
    _locationController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _bodyController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Notification body',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter notification details';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a location';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Post'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisasterPostCard extends StatefulWidget {
  final DisasterPost post;
  final bool showVolunteerButton;

  const _DisasterPostCard({
    required this.post,
    required this.showVolunteerButton,
  });

  @override
  State<_DisasterPostCard> createState() => _DisasterPostCardState();
}

class _DisasterPostCardState extends State<_DisasterPostCard> {
  bool _expanded = false;

  String _currentVolunteerId() {
    final p = _profileNotifier.value;
    final email = p?.email.trim() ?? '';
    if (email.isNotEmpty) return email.toLowerCase();
    final phone = p?.phone.trim() ?? '';
    if (phone.isNotEmpty) return phone;
    return 'anonymous';
  }

  void _respondOnce(BuildContext context) {
    final list = _postsNotifier.value;
    final index = list.indexWhere((p) => p.id == widget.post.id);
    if (index == -1) return;
    final volunteerId = _currentVolunteerId();
    final currentResponders = list[index].responderIds;
    if (currentResponders.contains(volunteerId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBanglaNotifier.value
                ? 'আপনি ইতিমধ্যে এই পোস্টে সাড়া দিয়েছেন।'
                : 'You already responded to this post.',
          ),
        ),
      );
      return;
    }
    final updatedResponders = {...currentResponders, volunteerId};
    final updated = list[index].copyWith(responderIds: updatedResponders);
    final newList = [...list];
    newList[index] = updated;
    _postsNotifier.value = newList;
  }

  void _deletePost(BuildContext context) {
    final list = _postsNotifier.value;
    final index = list.indexWhere((p) => p.id == widget.post.id);
    if (index == -1) return;
    final newList = [...list]..removeAt(index);
    _postsNotifier.value = newList;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isBanglaNotifier.value ? 'পোস্ট মুছে ফেলা হয়েছে।' : 'Post deleted.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final volunteerId = _currentVolunteerId();
    final hasResponded = widget.post.responderIds.contains(volunteerId);
    final post = widget.post;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final secondaryTextColor = isDark ? Colors.grey[300] : Colors.grey[700];

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.report_outlined, color: Colors.redAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    post.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (post.location.trim().isNotEmpty) ...[
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      post.location,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            Text(
              post.body,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: textColor),
              maxLines: _expanded ? null : 3,
              overflow: _expanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
            ),
            if (post.body.length > 120) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _expanded = !_expanded;
                    });
                  },
                  child: Text(_expanded ? 'Show less' : 'Read more'),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Responses: ${post.responses}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.green[isDark ? 300 : 700],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_dateFormatter.format(post.createdAt)}  ${_timeFormatter.format(post.createdAt)}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
                if (widget.showVolunteerButton)
                  hasResponded
                      ? Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Going',
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(
                          color: Colors.green[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                      : TextButton.icon(
                    onPressed: () async {
                      final p = _profileNotifier.value;
                      if (p?.isVolunteer != true) {
                        final shouldRegister = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Not a volunteer'),
                            content: const Text(
                              'Please register as a volunteer first.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(context, false),
                                child: Text(
                                  _isBanglaNotifier.value
                                      ? 'বন্ধ করুন'
                                      : 'Close',
                                ),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(context, true),
                                child: Text(
                                  _isBanglaNotifier.value
                                      ? 'নিবন্ধন করুন'
                                      : 'Register',
                                ),
                              ),
                            ],
                          ),
                        );
                        if (shouldRegister == true) {
                          if (!context.mounted) return;
                          showDialog<void>(
                            context: context,
                            builder: (_) =>
                            const _VolunteerRegistrationDialog(),
                          );
                        }
                        return;
                      }
                      _respondOnce(context);
                    },
                    icon: const Icon(Icons.volunteer_activism, size: 18),
                    label: Text(
                      isDark ? 'আমি সাহায্য করব' : 'I will help',
                    ),
                  ),
                if (!widget.showVolunteerButton)
                  Row(
                    children: [
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () async {
                          final titleController = TextEditingController(
                            text: post.title,
                          );
                          final bodyController = TextEditingController(
                            text: post.body,
                          );
                          final locationController = TextEditingController(
                            text: post.location,
                          );

                          final shouldSave = await showDialog<bool>(
                            context: context,
                            builder: (context) {
                              return AlertDialog(
                                title: const Text('Edit post'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextField(
                                        controller: titleController,
                                        decoration: const InputDecoration(
                                          labelText: 'Title',
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextField(
                                        controller: bodyController,
                                        minLines: 2,
                                        maxLines: 4,
                                        decoration: const InputDecoration(
                                          labelText: 'Body',
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextField(
                                        controller: locationController,
                                        decoration: const InputDecoration(
                                          labelText: 'Location',
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Save'),
                                  ),
                                ],
                              );
                            },
                          );

                          if (shouldSave == true) {
                            final newTitle = titleController.text.trim();
                            final newBody = bodyController.text.trim();
                            final newLocation = locationController.text.trim();
                            if (newTitle.isNotEmpty &&
                                newBody.isNotEmpty &&
                                newLocation.isNotEmpty) {
                              final list = _postsNotifier.value;
                              final index = list.indexWhere(
                                    (p) => p.id == post.id,
                              );
                              if (index != -1) {
                                final updated = list[index].copyWith(
                                  title: newTitle,
                                  body: newBody,
                                  location: newLocation,
                                );
                                final newList = [...list];
                                newList[index] = updated;
                                _postsNotifier.value = newList;
                              }
                            }
                          }

                          titleController.dispose();
                          bodyController.dispose();
                          locationController.dispose();
                        },
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit'),
                      ),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: () async {
                          final shouldDelete = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete this post?'),
                              content: const Text(
                                'This will remove the post for all volunteers.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (shouldDelete == true) {
                            if (!context.mounted) return;
                            _deletePost(context);
                          }
                        },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete'),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}