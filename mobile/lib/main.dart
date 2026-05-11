import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';

void main() {
  runApp(const WeatherApp());
}

class WeatherApp extends StatefulWidget {
  const WeatherApp({super.key});

  static _WeatherAppState of(BuildContext context) =>
      context.findAncestorStateOfType<_WeatherAppState>()!;

  @override
  State<WeatherApp> createState() => _WeatherAppState();
}

class _WeatherAppState extends State<WeatherApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  bool get isDark => _themeMode == ThemeMode.dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Apipi WeatherAPP',
      themeMode: _themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: const WeatherHomePage(),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorSchemeSeed: const Color(0xFF2ECC71),
    );
  }
}

// ─────────────────────────────────────────────
// DATA MODEL
// ─────────────────────────────────────────────
class WeatherData {
  final String city;
  final String country;
  final String countryCode;
  final double temp;
  final double feelsLike;
  final String condition;
  final int weatherCode;
  final int humidity;
  final double windSpeed;
  final String windDirection;
  final int rainChance;
  final bool isDay;
  final double lat;
  final double lon;
  final String timezone;

  WeatherData({
    required this.city,
    required this.country,
    required this.countryCode,
    required this.temp,
    required this.feelsLike,
    required this.condition,
    required this.weatherCode,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.rainChance,
    required this.isDay,
    required this.lat,
    required this.lon,
    required this.timezone,
  });

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    return WeatherData(
      city: json['city'] ?? 'Unknown',
      country: json['country'] ?? '',
      countryCode: (json['country_code'] ?? '').toString().toUpperCase(),
      temp: (json['temp'] ?? 0).toDouble(),
      feelsLike: (json['feels_like'] ?? json['temp'] ?? 0).toDouble(),
      condition: json['condition'] ?? 'Clear',
      weatherCode: json['weather_code'] ?? 0,
      humidity: (json['humidity'] ?? 0).toInt(),
      windSpeed: (json['wind_speed'] ?? 0).toDouble(),
      windDirection: json['wind_direction'] ?? '-',
      rainChance: (json['rain_chance'] ?? 0).toInt(),
      isDay: json['is_day'] ?? true,
      lat: (json['lat'] ?? 0).toDouble(),
      lon: (json['lon'] ?? 0).toDouble(),
      timezone: json['timezone'] ?? 'UTC',
    );
  }
}

// ─────────────────────────────────────────────
// HELPERS
// ─────────────────────────────────────────────

// Konversi country_code → emoji bendera
String countryCodeToFlag(String code) {
  if (code.length != 2) return '🌐';
  return code.toUpperCase().runes
      .map((r) => String.fromCharCode(r + 0x1F1A5))
      .join();
}

String getWeatherEmoji(String condition, bool isDay) {
  final c = condition.toLowerCase();
  if (c.contains('thunder') || c.contains('storm')) return '⛈️';
  if (c.contains('snow')) return '❄️';
  if (c.contains('rain shower')) return '🌦️';
  if (c.contains('rain') || c.contains('drizzle')) return '🌧️';
  if (c.contains('fog') || c.contains('mist')) return '🌫️';
  if (c.contains('partly')) return isDay ? '⛅' : '🌤️';
  if (c.contains('cloud')) return '☁️';
  return isDay ? '☀️' : '🌙';
}

// Gradient berdasarkan kondisi + siang/malam
List<Color> getGradientColors(String condition, bool isDay, bool isDarkMode) {
  final c = condition.toLowerCase();

  if (!isDay || c.contains('night')) {
    return isDarkMode
        ? [const Color(0xFF0D1B2A), const Color(0xFF1B2A3B)]
        : [const Color(0xFF1A237E), const Color(0xFF283593)];
  }
  if (c.contains('thunder') || c.contains('storm')) {
    return [const Color(0xFF1C1C2E), const Color(0xFF2C2C3E)];
  }
  if (c.contains('rain') || c.contains('drizzle')) {
    return [const Color(0xFF2C3E6B), const Color(0xFF1A2744)];
  }
  if (c.contains('cloud') || c.contains('fog')) {
    return [const Color(0xFF546E7A), const Color(0xFF37474F)];
  }
  if (c.contains('snow')) {
    return [const Color(0xFF90A4AE), const Color(0xFF607D8B)];
  }
  // Clear / sunny
  return isDarkMode
      ? [const Color(0xFF1B4332), const Color(0xFF0D2B1E)]
      : [const Color(0xFF27AE60), const Color(0xFF145A32)];
}

// ─────────────────────────────────────────────
// HOME PAGE
// ─────────────────────────────────────────────
class WeatherHomePage extends StatefulWidget {
  const WeatherHomePage({super.key});

  @override
  State<WeatherHomePage> createState() => _WeatherHomePageState();
}

class _WeatherHomePageState extends State<WeatherHomePage>
    with TickerProviderStateMixin {
  final TextEditingController _cityController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final Dio _dio = Dio();

  WeatherData? _weatherData;
  bool _isLoading = false;
  String? _errorMessage;

  late AnimationController _pulseController;
  late AnimationController _slideController;
  late Animation<double> _pulseAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeIn),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    _cityController.dispose();
    _focusNode.dispose();
    _dio.close();
    super.dispose();
  }

  Future<void> _fetchWeather() async {
    final city = _cityController.text.trim();
    if (city.isEmpty) {
      _showSnackbar('Masukkan nama kota terlebih dahulu');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _weatherData = null;
    });
    try {
      final response = await _dio.get(
        'http://localhost:8000/api/weather/$city',
        options: Options(
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        setState(() {
          _weatherData = WeatherData.fromJson(response.data);
          _isLoading = false;
        });
        _slideController.forward(from: 0);
      }
    } on DioException catch (e) {
      String msg = 'Terjadi kesalahan';
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        msg = 'Koneksi timeout. Cek server Laravel kamu.';
      } else if (e.type == DioExceptionType.connectionError) {
        msg = 'Tidak bisa konek ke server.\nPastikan Laravel jalan di port 8000.';
      } else if (e.response?.statusCode == 404) {
        msg = 'Kota "$city" tidak ditemukan.';
      } else if (e.response?.statusCode == 500) {
        msg = 'Error di server Laravel.';
      }
      setState(() {
        _isLoading = false;
        _errorMessage = msg;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: ${e.toString()}';
      });
    }
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF2C3E50),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Selamat Pagi ☀️';
    if (hour < 15) return 'Selamat Siang 🌤️';
    if (hour < 18) return 'Selamat Sore 🌇';
    return 'Selamat Malam 🌙';
  }

  @override
  Widget build(BuildContext context) {
    final appState = WeatherApp.of(context);
    final isDark = appState.isDark;

    final gradColors = _weatherData != null
        ? getGradientColors(_weatherData!.condition, _weatherData!.isDay, isDark)
        : getGradientColors('clear', true, isDark);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradColors,
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                _buildTopBar(isDark),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        _buildSearchBar(),
                        const SizedBox(height: 40),
                        if (_isLoading) _buildLoadingState(),
                        if (_errorMessage != null) _buildErrorState(),
                        if (_weatherData != null && !_isLoading)
                          _buildWeatherContent(),
                        if (_weatherData == null && !_isLoading && _errorMessage == null)
                          _buildEmptyState(),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── TOP BAR ───────────────────────────────
  Widget _buildTopBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cuaca',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withOpacity(0.95),
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                _getGreeting(),
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withOpacity(0.65),
                ),
              ),
            ],
          ),
          // Dark mode toggle
          GestureDetector(
            onTap: () => WeatherApp.of(context).toggleTheme(),
            child: ScaleTransition(
              scale: _pulseAnim,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.25)),
                ),
                child: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── SEARCH BAR ────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 18),
            child: Icon(Icons.search_rounded, color: Colors.white70, size: 22),
          ),
          Expanded(
            child: TextField(
              controller: _cityController,
              focusNode: _focusNode,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'Cari kota... (misal: Jakarta)',
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 15,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 18,
                ),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _fetchWeather(),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (_cityController.text.isNotEmpty)
            IconButton(
              onPressed: () {
                _cityController.clear();
                setState(() {});
              },
              icon: Icon(Icons.close, color: Colors.white.withOpacity(0.6), size: 18),
            ),
          GestureDetector(
            onTap: _fetchWeather,
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  // ─── LOADING ───────────────────────────────
  Widget _buildLoadingState() {
    return Column(
      children: [
        const SizedBox(height: 80),
        SizedBox(
          width: 48,
          height: 48,
          child: CircularProgressIndicator(
            color: Colors.white.withOpacity(0.8),
            strokeWidth: 2.5,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Memuat data cuaca...',
          style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 15),
        ),
      ],
    );
  }

  // ─── ERROR ─────────────────────────────────
  Widget _buildErrorState() {
    return Container(
      margin: const EdgeInsets.only(top: 40),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.wifi_off_rounded, color: Colors.redAccent, size: 40),
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: _fetchWeather,
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withOpacity(0.2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ─── EMPTY ─────────────────────────────────
  Widget _buildEmptyState() {
    return Column(
      children: [
        const SizedBox(height: 70),
        const Text('🌍', style: TextStyle(fontSize: 80)),
        const SizedBox(height: 24),
        Text(
          'Cari kota untuk melihat\ncuaca terkini',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: 16,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // ─── WEATHER CONTENT ───────────────────────
  Widget _buildWeatherContent() {
    final w = _weatherData!;
    final emoji = getWeatherEmoji(w.condition, w.isDay);
    final flag = countryCodeToFlag(w.countryCode);

    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: Column(
          children: [
            // Bendera + Nama Kota + Negara
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(flag, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.city.toUpperCase(),
                      style: TextStyle(
                        fontSize: 15,
                        letterSpacing: 3,
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (w.country.isNotEmpty)
                      Text(
                        w.country,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.55),
                          letterSpacing: 0.5,
                        ),
                      ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Emoji Cuaca
            Text(emoji, style: const TextStyle(fontSize: 90)),
            const SizedBox(height: 4),

            // Suhu Besar
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  w.temp.toStringAsFixed(0),
                  style: const TextStyle(
                    fontSize: 88,
                    fontWeight: FontWeight.w200,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Text(
                    '°C',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w300,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),

            // Feels like
            Text(
              'Terasa seperti ${w.feelsLike.toStringAsFixed(0)}°C',
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 10),

            // Badge kondisi
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                w.condition,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const SizedBox(height: 32),

            // STAT GRID 2x2
            _buildStatGrid(w),

            const SizedBox(height: 20),

            // Timezone info
            Text(
              '🕐 ${w.timezone.replaceAll('_', ' ')}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.45),
              ),
            ),

            const SizedBox(height: 20),

            // Refresh button
            GestureDetector(
              onTap: _fetchWeather,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Perbarui',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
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

  // ─── STAT GRID 2x2 ─────────────────────────
  Widget _buildStatGrid(WeatherData w) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.water_drop_outlined,
                label: 'Kelembapan',
                value: '${w.humidity}%',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.air_outlined,
                label: 'Angin',
                value: '${w.windSpeed.toStringAsFixed(1)} km/h',
                subtitle: w.windDirection,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.umbrella_outlined,
                label: 'Hujan',
                value: '${w.rainChance}%',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.thermostat_outlined,
                label: 'Terasa',
                value: '${w.feelsLike.toStringAsFixed(0)}°C',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white.withOpacity(0.65), size: 20),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withOpacity(0.55),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withOpacity(0.5),
              ),
            ),
        ],
      ),
    );
  }
}
