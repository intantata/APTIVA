<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\FaceAttempt;

class FaceAttemptController extends Controller
{
    // Daftar percobaan presensi yang wajahnya ditolak (untuk admin)
    public function index()
    {
        return response()->json([
            'success' => true,
            'data' => FaceAttempt::with('employee')->latest()->limit(200)->get(),
        ]);
    }
}
