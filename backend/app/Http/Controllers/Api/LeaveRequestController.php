<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\LeaveRequest;
use App\Models\Employee;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class LeaveRequestController extends Controller
{
    // Menampilkan daftar pengajuan
    public function index(Request $request)
    {
        $user = $request->user();

        $query = LeaveRequest::with('employee')
            ->latest();

        // Pegawai hanya dapat melihat pengajuannya sendiri
        if ($user->role !== 'admin') {
            $employee = Employee::where('user_id', $user->id)->first();

            if (!$employee) {
                return response()->json([
                    'success' => false,
                    'message' => 'Data pegawai tidak ditemukan.',
                ], 404);
            }

            $query->where('employee_id', $employee->id);
        }

        return response()->json([
            'success' => true,
            'message' => 'Data pengajuan berhasil diambil.',
            'data' => $query->get(),
        ]);
    }

    // Pegawai mengajukan izin/cuti
    public function store(Request $request)
    {
        // Admin (web) mengisi pengajuan atas nama pegawai
        if ($request->user()->role === 'admin') {
            return $this->storeByAdmin($request);
        }

        $employee = Employee::where(
            'user_id',
            $request->user()->id
        )->first();

        if (!$employee || $employee->status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => 'Data pegawai tidak ditemukan atau tidak aktif.',
            ], 403);
        }

        $validated = $request->validate([
            'type' => ['required', 'string', 'max:100'],
            'start_date' => ['required', 'date'],
            'end_date' => ['required', 'date', 'after_or_equal:start_date'],
            'reason' => ['required', 'string'],
        ]);

        $leave = LeaveRequest::create([
            'employee_id' => $employee->id,
            'type' => $validated['type'],
            'start_date' => $validated['start_date'],
            'end_date' => $validated['end_date'],
            'reason' => $validated['reason'],
            'status' => 'Menunggu',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan izin/cuti berhasil dikirim.',
            'data' => $leave->load('employee'),
        ], 201);
    }

    // Admin input pengajuan secara manual
    public function storeByAdmin(Request $request)
    {
        $validated = $request->validate([
            'employee_id' => [
                'required',
                'exists:employees,id',
            ],
            'type' => ['required', 'string', 'max:100'],
            'start_date' => ['required', 'date'],
            'end_date' => ['required', 'date', 'after_or_equal:start_date'],
            'reason' => ['required', 'string'],
            'status' => [
                'sometimes',
                Rule::in(['Menunggu', 'Disetujui', 'Ditolak']),
            ],
        ]);

        $leave = LeaveRequest::create([
            ...$validated,
            'status' => $validated['status'] ?? 'Menunggu',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan berhasil dicatat.',
            'data' => $leave->load('employee'),
        ], 201);
    }

    // Melihat detail pengajuan
    public function show(Request $request, $id)
    {
        $leave = LeaveRequest::with('employee')->findOrFail($id);

        if ($request->user()->role !== 'admin') {
            $employee = Employee::where(
                'user_id',
                $request->user()->id
            )->first();

            if (!$employee || $leave->employee_id !== $employee->id) {
                return response()->json([
                    'success' => false,
                    'message' => 'Kamu tidak memiliki akses ke pengajuan ini.',
                ], 403);
            }
        }

        return response()->json([
            'success' => true,
            'data' => $leave,
        ]);
    }

    // Admin mengubah pengajuan: data lengkap dan/atau status (setujui, tolak, kembalikan ke Menunggu).
    // Dipakai dashboard web; route PUT|PATCH /leaves/{id} mengarah ke sini.
    public function update(Request $request, $id)
    {
        $leave = LeaveRequest::findOrFail($id);

        $validated = $request->validate([
            'employee_id' => ['sometimes', 'exists:employees,id'],
            'type' => ['sometimes', 'string', 'max:100'],
            'start_date' => ['sometimes', 'date'],
            'end_date' => ['sometimes', 'date'],
            'reason' => ['sometimes', 'required', 'string'],
            'status' => ['sometimes', Rule::in(['Menunggu', 'Disetujui', 'Ditolak'])],
            'admin_note' => ['nullable', 'string'],
        ]);

        $start = Carbon::parse($validated['start_date'] ?? $leave->start_date);
        $end = Carbon::parse($validated['end_date'] ?? $leave->end_date);

        if ($end->lt($start)) {
            return response()->json([
                'success' => false,
                'message' => 'Tanggal selesai tidak boleh sebelum tanggal mulai.',
            ], 422);
        }

        $leave->update($validated);

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan berhasil diperbarui.',
            'data' => $leave->fresh()->load('employee'),
        ]);
    }

    // Admin menyetujui atau menolak pengajuan (versi lama, tidak lagi dipakai route)
    public function updateStatus(Request $request, $id)
    {
        $validated = $request->validate([
            'status' => [
                'required',
                Rule::in(['Disetujui', 'Ditolak']),
            ],
            'admin_note' => ['nullable', 'string'],
        ]);

        $leave = LeaveRequest::findOrFail($id);

        if ($leave->status !== 'Menunggu') {
            return response()->json([
                'success' => false,
                'message' => 'Pengajuan ini sudah diproses sebelumnya.',
            ], 409);
        }

        $leave->update([
            'status' => $validated['status'],
            'admin_note' => $validated['admin_note'] ?? null,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Status pengajuan berhasil diperbarui.',
            'data' => $leave->load('employee'),
        ]);
    }

    // Admin menghapus pengajuan
    public function destroy($id)
    {
        $leave = LeaveRequest::findOrFail($id);
        $leave->delete();

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan berhasil dihapus.',
        ]);
    }
}