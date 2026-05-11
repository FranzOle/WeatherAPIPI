<?php
 
namespace App\Http\Controllers;
 
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Cache;
use App\Models\Weather;
 
class WeatherController extends Controller
{
    private function mapWeatherCode(int $code): string
    {
        return match(true) {
            $code === 0                        => 'Clear',
            in_array($code, [1, 2])            => 'Partly Cloudy',
            $code === 3                        => 'Cloudy',
            in_array($code, [45, 48])          => 'Foggy',
            in_array($code, [51, 53, 55])      => 'Drizzle',
            in_array($code, [61, 63, 65])      => 'Rain',
            in_array($code, [71, 73, 75, 77])  => 'Snow',
            in_array($code, [80, 81, 82])      => 'Rain Showers',
            in_array($code, [85, 86])          => 'Snow Showers',
            in_array($code, [95, 96, 99])      => 'Thunderstorm',
            default                            => 'Unknown',
        };
    }
 
    private function mapWindDirection(float $deg): string
    {
        $dirs = ['N','NE','E','SE','S','SW','W','NW'];
        return $dirs[round($deg / 45) % 8];
    }
 
    
    public function getWeather($city)
    {
        $cacheKey = 'weather_' . strtolower($city);
        $weatherData = Cache::remember($cacheKey, now()->addMinutes(30), function () use ($city) {
            $geoResponse = Http::get("https://geocoding-api.open-meteo.com/v1/search", [
                'name'  => $city,
                'count' => 1,
            ]);
 
            $geoData = $geoResponse->json();
 
            if (!isset($geoData['results'][0])) {
                return null;
            }
 
            $location = $geoData['results'][0];
            $lat = $location['latitude'];
            $lon = $location['longitude'];
 
            $weatherResponse = Http::get("https://api.open-meteo.com/v1/forecast", [
                'latitude'         => $lat,
                'longitude'        => $lon,
                'current_weather'  => true,
                'hourly'           => 'relativehumidity_2m,apparent_temperature,precipitation_probability',
                'timezone'         => 'auto',
                'forecast_days'    => 1,
            ]);
 
            $data = $weatherResponse->json();
            $current = $data['current_weather'];
 
            $currentHour = (int) date('G');
            $humidity = $data['hourly']['relativehumidity_2m'][$currentHour] ?? 0;
            $feelsLike = $data['hourly']['apparent_temperature'][$currentHour] ?? $current['temperature'];
            $rainChance = $data['hourly']['precipitation_probability'][$currentHour] ?? 0;
 
            $weatherCode = (int) $current['weathercode'];
            $condition   = $this->mapWeatherCode($weatherCode);
            $windDir     = $this->mapWindDirection($current['winddirection']);
 
            $result = [
                'city'            => $location['name'],
                'country'         => $location['country'] ?? '',
                'country_code'    => $location['country_code'] ?? '',
                'temp'            => round($current['temperature'], 1),
                'feels_like'      => round($feelsLike, 1),
                'condition'       => $condition,
                'weather_code'    => $weatherCode,
                'humidity'        => $humidity,
                'wind_speed'      => round($current['windspeed'], 1),
                'wind_direction'  => $windDir,
                'rain_chance'     => $rainChance,
                'is_day'          => (bool) $current['is_day'],
                'lat'             => $lat,
                'lon'             => $lon,
                'timezone'        => $data['timezone'] ?? 'UTC',
            ];
 
            Weather::updateOrCreate(
                ['city' => $result['city']],
                [
                    'temp'          => $result['temp'],
                    'condition'     => $result['condition'],
                    'weather_code'  => $result['weather_code'],
                    'humidity'      => $result['humidity'],
                    'wind_speed'    => $result['wind_speed'],
                    'wind_direction'=> $current['winddirection'],
                    'lat'           => $lat,
                    'lon'           => $lon,
                ]
            );
 
            return $result;
        });
 
        if (!$weatherData) {
            return response()->json(['message' => "Kota '$city' tidak ditemukan"], 404);
        }
 
        return response()->json($weatherData);
    }
 
    public function history()
    {
        $history = Weather::orderBy('updated_at', 'desc')
            ->limit(10)
            ->get(['city', 'temp', 'condition', 'humidity', 'wind_speed', 'updated_at']);
 
        return response()->json($history);
    }
}