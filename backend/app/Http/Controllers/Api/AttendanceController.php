<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\Employee;
use App\Models\FaceAttempt;
use App\Models\OfficeSetting;
use App\Models\Schedule;
use App\Services\FaceException;
use App\Services\FaceVerifier;
use Carbon\Carbon;
use Carbon\CarbonInterface;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AttendanceController extends Controller
{
    private const DAYS = [1 => 'Sen', 2 => 'Sel', 3 => 'Rab', 4 => 'Kam', 5 => 'Jum', 6 => 'Sab', 7 => 'Min'];
    private const DEFAULT_START = '08:00:00';
    private const MANUAL_STATUSES = ['hadir', 'terlambat', 'izin', 'tidak_hadir'];

    // Riwayat presensi (admin: semua, pegawai: miliknya sendiri)
    public function index(Request $request)
    {
        $user = $request->user();
        $query = Attendance::with('employee')->orderByDesc('date')->orderByDesc('check_in');

        if ($user->role !== 'admin') {
            if (!$user->employee) {
                return $this->fail('Akun ini belum terhubung dengan data karyawan.', 403);
            }
            $query->where('employee_id', $user->employee->id);
        }

        return response()->json(['success' => true, 'data' => $query->get()]);
    }

    // Presensi masuk
    public function checkIn(Request $request, FaceVerifier $faces)
    {
        $target = $this->target($request);
        if ($target instanceof JsonResponse) {
            return $target;
        }

        $today = now()->toDateString();

        if (Attendance::where('employee_id', $target)->whereDate('date', $today)->exists()) {
            return $this->fail('Pegawai sudah memiliki catatan absensi hari ini.', 409);
        }

        $extra = [];
        if ($request->user()->role !== 'admin') {
            $extra = $this->verifyPresence($request, $faces, $target, 'check_in');
            if ($extra instanceof JsonResponse) {
                return $extra;
            }
        }

        [$status, $late] = $this->statusFor($target, now());

        $attendance = Attendance::create([
            'employee_id' => $target,
            'date' => $today,
            'check_in' => now()->format('H:i:s'),
            'status' => $status,
            'late_minutes' => $late,
        ] + $extra);

        return response()->json([
            'success' => true,
            'message' => $status === 'terlambat'
                ? "Presensi masuk tercatat, terlambat {$late} menit."
                : 'Absensi masuk berhasil dicatat.',
            'data' => $attendance->load('employee'),
        ], 201);
    }

    // Presensi pulang
    public function checkOut(Request $request, FaceVerifier $faces)
    {
        $target = $this->target($request);
        if ($target instanceof JsonResponse) {
            return $target;
        }

        $attendance = Attendance::where('employee_id', $target)
            ->whereDate('date', now()->toDateString())->first();

        if (!$attendance) {
            return $this->fail('Absensi masuk hari ini belum ditemukan.', 404);
        }
        if ($attendance->check_out !== null) {
            return $this->fail('Absensi pulang sudah dicatat.', 409);
        }

        $extra = [];
        if ($request->user()->role !== 'admin') {
            $extra = $this->verifyPresence($request, $faces, $target, 'check_out');
            if ($extra instanceof JsonResponse) {
                return $extra;
            }
        }

        $attendance->update(['check_out' => now()->format('H:i:s')] + $extra);

        return response()->json([
            'success' => true,
            'message' => 'Absensi pulang berhasil dicatat.',
            'data' => $attendance->fresh()->load('employee'),
        ]);
    }

    // Presensi hari ini milik pegawai yang login (untuk beranda Flutter)
    public function today(Request $request)
    {
        $employee = $request->user()->employee;

        if (!$employee) {
            return $this->fail('Akun ini belum terhubung dengan data karyawan.', 403);
        }

        return response()->json([
            'success' => true,
            'message' => 'Data absensi hari ini berhasil diambil.',
            'data' => Attendance::where('employee_id', $employee->id)
                ->whereDate('date', now()->toDateString())->first(),
        ]);
    }

    // Admin: tambah presensi manual (koreksi lupa absen, izin, tidak hadir)
    public function store(Request $request)
    {
        $data = $this->manualData($request);

        if (Attendance::where('employee_id', $data['employee_id'])->whereDate('date', $data['date'])->exists()) {
            return $this->fail('Pegawai sudah memiliki presensi pada tanggal tersebut. Gunakan edit untuk mengubahnya.', 409);
        }

        $attendance = Attendance::create($data);

        return response()->json([
            'success' => true,
            'message' => 'Presensi berhasil ditambahkan.',
            'data' => $attendance->load('employee'),
        ], 201);
    }

    // Admin: ubah presensi (foto & lokasi dari presensi wajah tidak ikut berubah)
    public function update(Request $request, $id)
    {
        $attendance = Attendance::findOrFail($id);
        $data = $this->manualData($request);

        $duplicate = Attendance::where('employee_id', $data['employee_id'])
            ->whereDate('date', $data['date'])
            ->where('id', '!=', $attendance->id)
            ->exists();

        if ($duplicate) {
            return $this->fail('Pegawai tersebut sudah memiliki presensi lain pada tanggal itu.', 409);
        }

        $attendance->update($data);

        return response()->json([
            'success' => true,
            'message' => 'Presensi berhasil diperbarui.',
            'data' => $attendance->fresh()->load('employee'),
        ]);
    }

    public function destroy($id)
    {
        Attendance::findOrFail($id)->delete();

        return response()->json(['success' => true, 'message' => 'Riwayat presensi berhasil dihapus.']);
    }

    /* ------------------------------------------------------------------ */

    // Validasi + penyusunan data untuk presensi yang diinput admin
    private function manualData(Request $request): array
    {
        $v = $request->validate([
            'employee_id' => 'required|exists:employees,id',
            'date' => 'required|date',
            'status' => ['required', Rule::in(self::MANUAL_STATUSES)],
            'check_in' => 'required_if:status,hadir,terlambat|nullable|date_format:H:i',
            'check_out' => 'nullable|date_format:H:i',
        ]);

        $checkIn = $v['check_in'] ?? null;
        $late = 0;

        // Menit terlambat dihitung dari jadwal pegawai, sama seperti presensi biasa
        if ($v['status'] === 'terlambat' && $checkIn) {
            [, $late] = $this->statusFor((int) $v['employee_id'], Carbon::parse($v['date'] . ' ' . $checkIn));
        }

        return [
            'employee_id' => (int) $v['employee_id'],
            'date' => $v['date'],
            'status' => $v['status'],
            'check_in' => $checkIn ? $checkIn . ':00' : null,
            'check_out' => ($v['check_out'] ?? null) ? $v['check_out'] . ':00' : null,
            'late_minutes' => $late,
        ];
    }

    // Admin boleh input untuk pegawai lain; pegawai hanya untuk dirinya sendiri.
    private function target(Request $request): int|JsonResponse
    {
        $user = $request->user();

        if ($user->role === 'admin') {
            return (int) $request->validate(['employee_id' => 'required|exists:employees,id'])['employee_id'];
        }

        $employee = $user->employee;
        if (!$employee || $employee->status !== 'active') {
            return $this->fail('Akun ini belum terhubung dengan pegawai aktif.', 403);
        }

        return $employee->id;
    }

    // Cek lokasi + wajah. Mengembalikan kolom tambahan untuk disimpan, atau JsonResponse bila ditolak.
    private function verifyPresence(Request $request, FaceVerifier $faces, int $employeeId, string $kind): array|JsonResponse
    {
        $request->validate([
            'photo' => 'required|image|mimes:jpg,jpeg,png|max:5120',
            'latitude' => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
        ]);

        $lat = (float) $request->input('latitude');
        $lng = (float) $request->input('longitude');

        // 1. Lokasi (dihitung di server, bukan di aplikasi). Sah bila di dalam radius SALAH SATU lokasi presensi.
        $offices = OfficeSetting::all();
        if ($offices->isNotEmpty()) {
            $inside = false;
            $nearest = null;
            $nearestDist = PHP_INT_MAX;

            foreach ($offices as $o) {
                $d = $this->distanceMeters($lat, $lng, $o->latitude, $o->longitude);
                if ($d <= $o->radius_m) {
                    $inside = true;
                    break;
                }
                if ($d < $nearestDist) {
                    $nearestDist = $d;
                    $nearest = $o;
                }
            }

            if (!$inside) {
                return $this->fail(
                    "Anda berada di luar area presensi. Lokasi terdekat: {$nearest->name} ({$nearestDist} m, maksimal {$nearest->radius_m} m).",
                    422
                );
            }
        }

        // 2. Wajah
        $score = null;
        if (config('services.face.required')) {
            $employee = Employee::findOrFail($employeeId);

            if (empty($employee->face_embedding)) {
                return $this->fail('Wajah Anda belum didaftarkan. Hubungi admin.', 422);
            }

            try {
                $result = $faces->verify($request->file('photo'), $employee->face_embedding);
            } catch (FaceException $e) {
                if ($e->reason === 'unavailable') {
                    return $this->fail($e->userMessage(), 503);
                }
                $this->logAttempt($request, $employeeId, null, $e->userMessage());

                return $this->fail($e->userMessage(), 422);
            }

            $score = $result['distance'];

            if (!$result['match']) {
                $this->logAttempt($request, $employeeId, $score, 'Wajah tidak cocok dengan data pegawai');

                return $this->fail('Wajah tidak cocok dengan data pegawai. Presensi ditolak.', 403);
            }
        }

        $data = [
            "{$kind}_photo" => $request->file('photo')->store('attendances/photos', 'public'),
            "{$kind}_lat" => $lat,
            "{$kind}_lng" => $lng,
        ];
        if ($kind === 'check_in') {
            $data['face_score'] = $score;
        }

        return $data;
    }

    private function logAttempt(Request $request, int $employeeId, ?float $score, string $reason): void
    {
        FaceAttempt::create([
            'employee_id' => $employeeId,
            'photo' => $request->file('photo')->store('face_attempts', 'public'),
            'score' => $score,
            'reason' => $reason,
        ]);
    }

    // Status hadir/terlambat berdasarkan jadwal pegawai hari itu
    private function statusFor(int $employeeId, CarbonInterface $now): array
    {
        $tolerance = OfficeSetting::first()?->tolerance_minutes ?? 15;
        $day = self::DAYS[$now->dayOfWeekIso];

        $schedule = Schedule::where('employee_id', $employeeId)
            ->where(function ($q) use ($now, $day) {
                $q->whereDate('date', $now->toDateString())
                  ->orWhere(fn ($q2) => $q2->whereNull('date')->where('days', 'like', "%{$day}%"));
            })
            ->orderByRaw('date is null') // jadwal khusus tanggal didahulukan
            ->first();

        $start = Carbon::parse($now->toDateString() . ' ' . ($schedule->start_time ?? self::DEFAULT_START), $now->timezone);
        $late = max(0, (int) floor($start->diffInMinutes($now, false)));

        return [$late > $tolerance ? 'terlambat' : 'hadir', $late];
    }

    private function distanceMeters(float $lat1, float $lng1, float $lat2, float $lng2): int
    {
        $r = 6371000;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return (int) round(2 * $r * asin(min(1, sqrt($a))));
    }

    private function fail(string $message, int $code): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $code);
    }
}