<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Weather extends Model
{
    protected $fillable = [
        'city',
        'temp',
        'condition',
        'weather_code',
        'humidity',
        'wind_speed',
        'wind_direction',
        'lat',
        'lon',
    ];
    use HasFactory;
}
