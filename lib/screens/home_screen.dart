import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/weather.dart';
import '../services/weather_service.dart';

enum _ErrorType { none, search, request, location }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final WeatherService _service = WeatherService();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  bool _loading = false;
  _ErrorType _error = _ErrorType.none;
  String? _errorMessage;
  Map<String, dynamic>? _currentPayload;
  List<DailyForecast> _daily = [];
  List<_HourlyPoint> _hourlyForSelected = [];
  int _selectedDayIndex = 0;
  int _hoveredDayIndex = -1;
  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _controller.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String _getWeatherIcon(int code) {
    if (code == 0) return "assets/images/Sunny.png";
    if (code >= 1 && code <= 3) return "assets/images/Cloudy.png";
    if (code == 45 || code == 48) return "assets/images/Fog.png";
    if ((code >= 51 && code <= 65)) return "assets/images/Rainy.png";
    if ((code >= 71 && code <= 75)) return "assets/images/Snow.png";
    if (code == 95) return "assets/images/Storm.png";
    if (code == 96 || code == 99) return "assets/images/StormWindy.png";
    return "assets/images/Cloudy.png";
  }

  String _bgForCode(int? code) {
    if (code == null) return 'assets/images/background.jpg';
    if (code == 0) return 'assets/images/sunny.jpg';
    if (code >= 1 && code <= 3) return 'assets/images/dark.jpg';
    if (code >= 45 && code <= 48) return 'assets/images/raining.jpg';
    if ((code >= 51 && code <= 65) || (code >= 80 && code <= 82))
      return 'assets/images/raining.jpg';
    if (code >= 71 && code <= 75) return 'assets/images/raining.jpg';
    return 'assets/images/dark.jpg';
  }

  String _conditionText(int code) {
    try {
      return weatherCodeToText(code);
    } catch (_) {
      if (code == 0) return 'Clear';
      if (code >= 1 && code <= 3) return 'Partly cloudy';
      if (code >= 45 && code <= 48) return 'Fog';
      if (code >= 51 && code <= 65) return 'Rain';
      if (code >= 71 && code <= 75) return 'Snow';
      if (code >= 95) return 'Thunder';
      return 'Unknown';
    }
  }

  void _startLoading() => setState(() {
        _loading = true;
        _error = _ErrorType.none;
        _errorMessage = null;
      });

  void _stopLoading() => setState(() => _loading = false);

  void _setError(_ErrorType type, [String? message]) => setState(() {
        _error = type;
        _errorMessage = message;
        _loading = false;
      });

  Future<void> _search() async {
    final city = _controller.text.trim();
    if (city.isEmpty) return;

    _startLoading();
    try {
      final geo = await _service.geocodeCity(city);
      if (geo == null) {
        _setError(_ErrorType.search,
            'City "$city" not found!\n\n invalid city name ! 🚨\n\n- ');
        return;
      }

      final payload = await _service.fetchWeather(geo['lat'], geo['lon']);
      if (payload == null) {
        _setError(_ErrorType.request, 'Could not fetch weather data');
        return;
      }

      final daily = payload['daily'];
      final List<DailyForecast> dailyList = [];
      final List<String> times = List<String>.from(daily['time']);
      final List<num> tmax = List<num>.from(daily['temperature_2m_max']);
      final List<num> tmin = List<num>.from(daily['temperature_2m_min']);
      final List<num> wcodes = List<num>.from(daily['weathercode']);
      final List<String> sunrises = List<String>.from(daily['sunrise']);
      final List<String> sunsets = List<String>.from(daily['sunset']);

      for (int i = 0; i < times.length; i++) {
        dailyList.add(DailyForecast(
          date: times[i],
          max: tmax[i].toDouble(),
          min: tmin[i].toDouble(),
          weatherCode: wcodes[i].toInt(),
          sunrise: sunrises[i],
          sunset: sunsets[i],
        ));
      }

      setState(() {
        _currentPayload = payload;
        _daily = dailyList;
        _selectedDayIndex = 0;
        _hourlyForSelected = [];
        _hoveredDayIndex = -1;
      });

      await _loadHourlyForDay(_selectedDayIndex);
      _animController.forward(from: 0);
      _stopLoading();
    } catch (e) {
      _setError(_ErrorType.request, e.toString());
    }
  }

  Future<void> _loadHourlyForDay(int dayIndex) async {
    if (_daily.isEmpty || _currentPayload == null) return;
    try {
      final city = _controller.text.trim();
      if (city.isEmpty) return;

      final geo = await _service.geocodeCity(city);
      if (geo == null) return;

      final payload =
          await _service.fetchWeatherWithHourly(geo['lat'], geo['lon']);
      if (payload == null || payload['hourly'] == null) return;

      final hourly = payload['hourly'];
      final List<String> times = List<String>.from(hourly['time']);
      final List<num> temps = List<num>.from(hourly['temperature_2m']);
      final List<num> wcodes = List<num>.from(hourly['weathercode']);

      final dayDate = DateFormat('yyyy-MM-dd')
          .format(DateTime.parse(_daily[dayIndex].date));
      final List<_HourlyPoint> points = [];
      for (int i = 0; i < times.length; i++) {
        if (times[i].toString().startsWith(dayDate)) {
          points.add(_HourlyPoint(
            time: DateTime.parse(times[i]).toLocal(),
            temp: temps[i].toDouble(),
            code: wcodes[i].toInt(),
          ));
        }
      }

      setState(() {
        _hourlyForSelected = points;
      });
    } catch (e) {
      setState(() {
        _hourlyForSelected = [];
      });
    }
  }

  void _onTapDay(int index) async {
    if (index < 0 || index >= _daily.length) return;
    setState(() {
      _selectedDayIndex = index;
      _hourlyForSelected = [];
    });
    _animController.forward(from: 0);
    await _loadHourlyForDay(index);
  }

  @override
  Widget build(BuildContext context) {
    final int? codeForBg =
        _daily.isNotEmpty ? _daily[_selectedDayIndex].weatherCode : null;
    final bgAsset = _bgForCode(codeForBg);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Stack(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 800),
                  child: Image.asset(
                    bgAsset,
                    key: ValueKey(bgAsset),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
              child: Container(color: Colors.black.withOpacity(0.28))),
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
              child: Column(
                children: [
                  _buildSearchBar(),
                  const SizedBox(height: 18),
                  if (_error != _ErrorType.none) _buildErrorCard(),
                  if (_loading) _buildLoadingShimmer(),
                  if (!_loading && _error == _ErrorType.none)
                    _buildWeatherContent(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.white70),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _searchFocusNode,
                    style: const TextStyle(
                        color: Colors.white, fontFamily: 'Roboto'),
                    decoration: const InputDecoration(
                      hintText: 'Search city',
                      hintStyle: TextStyle(
                          color: Colors.white54, fontFamily: 'Roboto'),
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  onPressed: _search,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: () {
            // TODO: Implement location service
          },
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.my_location, color: Colors.white),
          ),
        )
      ],
    );
  }

  Widget _buildErrorCard() {
    String img = 'assets/images/requestError.png';
    String msg = _errorMessage ?? 'Something went wrong';

    switch (_error) {
      case _ErrorType.search:
        img = 'assets/images/searchError.png';
        msg = _errorMessage ?? 'City not found';
        break;
      case _ErrorType.request:
        img = 'assets/images/requestError.png';
        msg = _errorMessage ?? 'Network error';
        break;
      case _ErrorType.location:
        img = 'assets/images/locError.png';
        msg = _errorMessage ?? 'Location unavailable';
        break;
      default:
        img = 'assets/images/requestError.png';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Image.asset(img, width: 100),
          const SizedBox(height: 12),
          Text(
            msg,
            style: const TextStyle(
                color: Colors.white70, fontSize: 14, fontFamily: 'Roboto'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            '- Weather App by Zahid Abbas team',
            style: TextStyle(
                color: Colors.white54, fontSize: 12, fontFamily: 'Roboto'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _error = _ErrorType.none;
                _errorMessage = null;
              });
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white24),
            child: const Text('Try Again',
                style: TextStyle(color: Colors.white, fontFamily: 'Roboto')),
          )
        ],
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return const Expanded(
      child: Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );
  }

  Widget _buildWeatherContent() {
    if (_daily.isEmpty) {
      return Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search,
                  size: 64, color: Colors.white.withOpacity(0.3)),
              const SizedBox(height: 16),
              const Text(
                'Search for a city to see weather',
                style: TextStyle(
                    color: Colors.white70, fontSize: 16, fontFamily: 'Roboto'),
              ),
              const SizedBox(height: 8),
              const Text(
                '- Developed by Zahid Abbas',
                style: TextStyle(
                    color: Colors.white54, fontSize: 12, fontFamily: 'Roboto'),
              ),
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            _buildMainWeatherCard(),
            const SizedBox(height: 16),
            _buildHourlyForecast(),
            const SizedBox(height: 16),
            _buildDailyForecast(),
            const SizedBox(height: 8),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildMainWeatherCard() {
    final df = _daily[_selectedDayIndex];
    final icon = _getWeatherIcon(df.weatherCode);
    final cond = _conditionText(df.weatherCode);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Image.asset(icon, width: 80, height: 80),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEEE, MMM d')
                          .format(DateTime.parse(df.date).toLocal()),
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${df.max.toStringAsFixed(0)}° / ${df.min.toStringAsFixed(0)}°',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Roboto',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(cond,
                        style: const TextStyle(
                            color: Colors.white70, fontFamily: 'Roboto')),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text('Day',
                              style: TextStyle(
                                  color: Colors.white70, fontFamily: 'Roboto')),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(cond,
                              style: const TextStyle(
                                  color: Colors.white70, fontFamily: 'Roboto')),
                        ),
                      ],
                    )
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.wb_sunny, color: Colors.amber, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat('hh:mm a')
                            .format(DateTime.parse(df.sunrise).toLocal()),
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontFamily: 'Roboto'),
                      )
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.nightlight_round,
                          color: Colors.orangeAccent, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat('hh:mm a')
                            .format(DateTime.parse(df.sunset).toLocal()),
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontFamily: 'Roboto'),
                      )
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHourlyForecast() {
    if (_hourlyForSelected.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            'Hourly forecast not available',
            style: TextStyle(
                color: Colors.white.withOpacity(0.6), fontFamily: 'Roboto'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 8.0, bottom: 8),
          child: Text(
            'HOURLY FORECAST',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'Roboto',
            ),
          ),
        ),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _hourlyForSelected.length,
            itemBuilder: (context, index) {
              final point = _hourlyForSelected[index];
              final icon = _getWeatherIcon(point.code);
              return Container(
                width: 80,
                margin: EdgeInsets.only(
                    right: index == _hourlyForSelected.length - 1 ? 0 : 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('ha').format(point.time).toLowerCase(),
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 8),
                    Image.asset(icon, width: 32, height: 32),
                    const SizedBox(height: 8),
                    Text(
                      '${point.temp.toStringAsFixed(0)}°',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Roboto',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDailyForecast() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 8.0, bottom: 8),
          child: Text(
            '7-DAY FORECAST',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'Roboto',
            ),
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _daily.length,
            itemBuilder: (context, index) {
              final d = _daily[index];
              final dayLabel = index == 0
                  ? 'Today'
                  : DateFormat('EEE').format(DateTime.parse(d.date));
              final icon = _getWeatherIcon(d.weatherCode);
              final isSelected = index == _selectedDayIndex;
              final isHovered = index == _hoveredDayIndex;

              return MouseRegion(
                onEnter: (_) => setState(() => _hoveredDayIndex = index),
                onExit: (_) => setState(() => _hoveredDayIndex = -1),
                child: GestureDetector(
                  onTap: () => _onTapDay(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: EdgeInsets.only(
                      right: index == _daily.length - 1 ? 0 : 12,
                    ),
                    width: 100,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withOpacity(0.18)
                          : (isHovered
                              ? Colors.white.withOpacity(0.12)
                              : Colors.white.withOpacity(0.06)),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? Colors.white38
                            : (isHovered ? Colors.white30 : Colors.white24),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          dayLabel,
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            fontFamily: 'Roboto',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Image.asset(icon, width: 36, height: 36),
                        const SizedBox(height: 6),
                        Text(
                          '${d.max.toStringAsFixed(0)}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            fontFamily: 'Roboto',
                          ),
                        ),
                        Text(
                          '${d.min.toStringAsFixed(0)}°',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 12,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.0),
      child: Column(
        children: [
          Text(
            'Tap a day to view details • Hover for effects',
            style: TextStyle(
                color: Colors.white54, fontSize: 11, fontFamily: 'Roboto'),
          ),
          SizedBox(height: 4),
          Text(
            'Developed by Zahid Abbas',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 10,
              fontStyle: FontStyle.italic,
              fontFamily: 'Roboto',
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyPoint {
  final DateTime time;
  final double temp;
  final int code;

  _HourlyPoint({required this.time, required this.temp, required this.code});
}
