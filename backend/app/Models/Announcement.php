<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Announcement extends Model
{
    protected $fillable = ['title', 'message', 'employee_id'];

    public function employee()
    {
        return $this->belongsTo(Employee::class);
    }
}
