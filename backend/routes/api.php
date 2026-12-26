<?php

use App\Http\Controllers\Api\AnnouncementController;
use App\Http\Controllers\Api\AttendanceController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\EmployeeController;
use App\Http\Controllers\Api\FaceAttemptController;
use App\Http\Controllers\Api\LeaveRequestController;
use App\Http\Controllers\Api\OfficeSettingController;
use App\Http\Controllers\Api\ScheduleController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::get('/user', function (Request $request) {
    return $request->user();
})->middleware('auth:sanctum');

Route::get('/aptiva', function () {
    return response()->json([
        'success' => true,
        'message' => 'API APTIVA berhasil dijalankan!',
        'application' => 'APTIVA',
    ]);
});

// Login (admin: email, pegawai: employee_number) — dibatasi 10x per menit
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
    Route::post('/me', [AuthController::class, 'updateProfile']);

    // Presensi
    Route::get('/attendances', [AttendanceController::class, 'index']);
    Route::get('/attendances/today', [AttendanceController::class, 'today']);
    Route::post('/attendances/check-in', [AttendanceController::class, 'checkIn']);
    Route::post('/attendances/check-out', [AttendanceController::class, 'checkOut']);

    // Jadwal, cuti, pengaturan kantor (pegawai hanya melihat data miliknya)
    Route::get('/schedules', [ScheduleController::class, 'index']);
    Route::get('/leaves', [LeaveRequestController::class, 'index']);
    Route::post('/leaves', [LeaveRequestController::class, 'store']);
    Route::get('/leaves/{id}', [LeaveRequestController::class, 'show']);
    Route::get('/office-settings', [OfficeSettingController::class, 'index']);
    Route::get('/announcements', [AnnouncementController::class, 'index']);

    Route::middleware('admin')->group(function () {
        // Pengumuman
        Route::post('/announcements', [AnnouncementController::class, 'store']);
        Route::delete('/announcements/{id}', [AnnouncementController::class, 'destroy']);

        // Pegawai
        Route::get('/employees', [EmployeeController::class, 'index']);
        Route::post('/employees', [EmployeeController::class, 'store']);
        Route::get('/employees/{id}', [EmployeeController::class, 'show']);
        Route::match(['put', 'post'], '/employees/{id}', [EmployeeController::class, 'update']); // POST + _method=PUT untuk upload foto
        Route::delete('/employees/{id}', [EmployeeController::class, 'destroy']);
        Route::post('/employees/{id}/face', [EmployeeController::class, 'enrollFace']);

        // Presensi, jadwal, cuti
        Route::post('/attendances', [AttendanceController::class, 'store']);
        Route::put('/attendances/{id}', [AttendanceController::class, 'update']);
        Route::delete('/attendances/{id}', [AttendanceController::class, 'destroy']);
        Route::post('/schedules', [ScheduleController::class, 'store']);
        Route::put('/schedules/{id}', [ScheduleController::class, 'update']);
        Route::delete('/schedules/{id}', [ScheduleController::class, 'destroy']);
        Route::match(['put', 'patch'], '/leaves/{id}', [LeaveRequestController::class, 'update']);
        Route::delete('/leaves/{id}', [LeaveRequestController::class, 'destroy']);

        // Wajah ditolak & pengaturan kantor
        Route::get('/face-attempts', [FaceAttemptController::class, 'index']);
        Route::post('/office-settings', [OfficeSettingController::class, 'store']);
        Route::put('/office-settings/{id}', [OfficeSettingController::class, 'update']);
        Route::delete('/office-settings/{id}', [OfficeSettingController::class, 'destroy']);
    });
});