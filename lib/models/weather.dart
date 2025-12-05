class DailyForecast {
  final String date;
  final double max;
  final double min;
  final int weatherCode;
  final String sunrise;
  final String sunset;

  DailyForecast({
    required this.date,
    required this.max,
    required this.min,
    required this.weatherCode,
    required this.sunrise,
    required this.sunset,
  });
}

String weatherCodeToText(int code) {
  switch (code) {
    case 0: return 'Clear';
    case 1:
    case 2:
    case 3: return 'Partly cloudy';
    case 45:
    case 48: return 'Fog';
    case 51:
    case 53:
    case 55: return 'Drizzle';
    case 61:
    case 63:
    case 65: return 'Rain';
    case 71:
    case 73:
    case 75: return 'Snow';
    case 95:
    case 96:
    case 99: return 'Thunderstorm';
    default: return 'Unknown';
  }
}
