<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Storage;

class Attendance extends Model
{
    protected $fillable = [
        'employee_id', 'date', 'check_in', 'check_out', 'status',
        'check_in_photo', 'check_out_photo',
        'check_in_lat', 'check_in_lng', 'check_out_lat', 'check_out_lng',
        'face_score', 'late_minutes',
    ];

    protected $appends = ['check_in_photo_url', 'check_out_photo_url'];

    protected function casts(): array
    {
        return [
            'date' => 'date',
            'face_score' => 'float',
            'late_minutes' => 'integer',
        ];
    }

    public function getCheckInPhotoUrlAttribute(): ?string
    {
        return $this->check_in_photo ? Storage::disk('public')->url($this->check_in_photo) : null;
    }

    public function getCheckOutPhotoUrlAttribute(): ?string
    {
        return $this->check_out_photo ? Storage::disk('public')->url($this->check_out_photo) : null;
    }

    public function employee(): BelongsTo
    {
        return $this->belongsTo(Employee::class);
    }
}
