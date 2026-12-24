<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Storage;

class Employee extends Model
{
    protected $fillable = [
        'user_id', 'employee_number', 'name', 'email', 'phone', 'department',
        'position', 'photo', 'status',
        'face_embedding', 'face_photo', 'face_registered_at',
    ];

    // embedding tidak boleh ikut keluar lewat API
    protected $hidden = ['face_embedding'];

    protected $appends = ['photo_url', 'face_registered'];

    protected function casts(): array
    {
        return [
            'face_embedding' => 'array',
            'face_registered_at' => 'datetime',
        ];
    }

    public function getPhotoUrlAttribute(): ?string
    {
        return $this->photo ? Storage::disk('public')->url($this->photo) : null;
    }

    public function getFaceRegisteredAttribute(): bool
    {
        return !empty($this->face_embedding);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function attendances(): HasMany
    {
        return $this->hasMany(Attendance::class);
    }

    public function leaveRequests(): HasMany
    {
        return $this->hasMany(LeaveRequest::class);
    }

    public function schedules(): HasMany
    {
        return $this->hasMany(Schedule::class);
    }
}
