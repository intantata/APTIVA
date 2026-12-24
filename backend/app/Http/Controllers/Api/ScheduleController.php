<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Schedule;
use Illuminate\Http\Request;

class ScheduleController extends Controller
{
    // Admin: semua jadwal. Pegawai: jadwal miliknya.
    public function index(Request $request)
    {
        $user = $request->user();
        $query = Schedule::with('employee')->orderBy('date')->orderBy('start_time');

        if ($user->role !== 'admin') {
            if (!$user->employee) {
                return response()->json(['success' => false, 'message' => 'Akun belum terhubung dengan pegawai.'], 403);
            }
            $query->where('employee_id', $user->employee->id);
        }

        return response()->json(['success' => true, 'data' => $query->get()]);
    }

    public function store(Request $request)
    {
        $schedule = Schedule::create($this->rules($request));

        return response()->json(['success' => true, 'message' => 'Jadwal berhasil disimpan.', 'data' => $schedule->load('employee')], 201);
    }

    public function update(Request $request, $id)
    {
        $schedule = Schedule::findOrFail($id);
        $schedule->update($this->rules($request));

        return response()->json(['success' => true, 'message' => 'Jadwal berhasil diperbarui.', 'data' => $schedule->load('employee')]);
    }

    public function destroy($id)
    {
        Schedule::findOrFail($id)->delete();

        return response()->json(['success' => true, 'message' => 'Jadwal berhasil dihapus.']);
    }

    private function rules(Request $request): array
    {
        $v = $request->validate([
            'employee_id' => 'required|exists:employees,id',
            'type' => 'nullable|string|max:50',
            'shift_name' => 'nullable|string|max:100',
            'start_time' => 'required|date_format:H:i',
            'end_time' => 'required|date_format:H:i',
            'days' => 'nullable',
            'date' => 'nullable|date',
            'note' => 'nullable|string',
        ]);

        if (is_array($v['days'] ?? null)) {
            $v['days'] = implode(',', $v['days']);
        }

        return $v;
    }
}
