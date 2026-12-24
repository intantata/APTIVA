<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Employee;
use App\Models\User;
use App\Services\FaceException;
use App\Services\FaceVerifier;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class EmployeeController extends Controller
{
    public function index()
    {
        return response()->json([
            'success' => true,
            'message' => 'Data Pegawai Berhasil Diambil.',
            'data' => Employee::latest()->get(),
        ]);
    }

    // Tambah pegawai + otomatis buat akun login (ID pegawai + kata sandi dari admin)
    public function store(Request $request)
    {
        $validated = $request->validate([
            'employee_number' => 'required|string|max:50|unique:employees,employee_number',
            'name' => 'required|string|max:255',
            'email' => 'nullable|email|max:255|unique:employees,email|unique:users,email',
            'phone' => 'nullable|string|max:20',
            'department' => 'required|string|max:100',
            'position' => 'required|string|max:100',
            'password' => 'required|string|min:6|max:100',
            'photo' => 'nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
            'status' => 'sometimes|in:active,inactive',
        ]);

        if ($request->hasFile('photo')) {
            $validated['photo'] = $request->file('photo')->store('employees/photos', 'public');
        }

        $employee = DB::transaction(function () use ($validated) {
            // password di User sudah di-cast 'hashed', jadi kirim teks biasa (jangan Hash::make lagi).
            $user = User::create([
                'name' => $validated['name'],
                'email' => $validated['email'] ?? strtolower($validated['employee_number']) . '@aptiva.local',
                'password' => $validated['password'],
                'role' => 'employee',
            ]);

            unset($validated['password']);
            $validated['user_id'] = $user->id;
            $validated['status'] = $validated['status'] ?? 'active';

            return Employee::create($validated);
        });

        return response()->json([
            'success' => true,
            'message' => 'Pegawai berhasil ditambahkan.',
            'data' => $employee,
        ], 201);
    }

    public function show(string $id)
    {
        $employee = Employee::find($id);

        if (!$employee) {
            return response()->json(['success' => false, 'message' => 'Pegawai tidak ditemukan.'], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail pegawai berhasil diambil.',
            'data' => $employee,
        ]);
    }

    // Catatan: kalau mengirim foto, gunakan POST + field _method=PUT (PUT multipart tidak terbaca Laravel).
    public function update(Request $request, string $id)
    {
        $employee = Employee::find($id);

        if (!$employee) {
            return response()->json(['success' => false, 'message' => 'Pegawai tidak ditemukan.'], 404);
        }

        $userId = $employee->user_id ?? 0;

        $validated = $request->validate([
            'employee_number' => 'sometimes|required|string|max:50|unique:employees,employee_number,' . $id,
            'name' => 'sometimes|required|string|max:255',
            'email' => 'sometimes|nullable|email|max:255|unique:employees,email,' . $id . '|unique:users,email,' . $userId,
            'phone' => 'sometimes|nullable|string|max:20',
            'department' => 'sometimes|required|string|max:100',
            'position' => 'sometimes|required|string|max:100',
            'password' => 'sometimes|nullable|string|min:6|max:100',
            'photo' => 'sometimes|nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
            'status' => 'sometimes|in:active,inactive',
        ]);

        if ($request->hasFile('photo')) {
            if ($employee->photo) {
                Storage::disk('public')->delete($employee->photo);
            }
            $validated['photo'] = $request->file('photo')->store('employees/photos', 'public');
        }

        DB::transaction(function () use ($employee, &$validated) {
            $password = $validated['password'] ?? null;
            unset($validated['password']);

            $employee->update($validated);

            if ($user = $employee->user) {
                $changes = array_filter([
                    'name' => $validated['name'] ?? null,
                    'email' => $validated['email'] ?? null,
                    'password' => $password,
                ]);
                if ($changes) {
                    $user->update($changes);
                }
                // Dinonaktifkan atau ganti password -> semua sesi lama dicabut
                if ($password || ($validated['status'] ?? 'active') === 'inactive') {
                    $user->tokens()->delete();
                }
            }
        });

        return response()->json([
            'success' => true,
            'message' => 'Data pegawai berhasil diperbarui.',
            'data' => $employee->fresh(),
        ]);
    }

    public function destroy(string $id)
    {
        $employee = Employee::find($id);

        if (!$employee) {
            return response()->json(['success' => false, 'message' => 'Pegawai tidak ditemukan.'], 404);
        }

        DB::transaction(function () use ($employee) {
            foreach (['photo', 'face_photo'] as $col) {
                if ($employee->$col) {
                    Storage::disk('public')->delete($employee->$col);
                }
            }

            $user = $employee->user;
            $employee->delete();

            if ($user) {
                $user->tokens()->delete();
                $user->delete();
            }
        });

        return response()->json(['success' => true, 'message' => 'Data pegawai berhasil dihapus.']);
    }

    // Admin mendaftarkan wajah pegawai (1-5 foto: depan, sedikit kiri/kanan, dll).
    public function enrollFace(Request $request, FaceVerifier $faces, string $id)
    {
        $employee = Employee::findOrFail($id);

        $request->validate([
            'photos' => 'required|array|min:1|max:5',
            'photos.*' => 'image|mimes:jpg,jpeg,png|max:5120',
        ]);

        $embeddings = [];
        foreach ($request->file('photos') as $i => $file) {
            try {
                $embeddings[] = $faces->embed($file);
            } catch (FaceException $e) {
                return response()->json([
                    'success' => false,
                    'message' => 'Foto ke-' . ($i + 1) . ': ' . $e->userMessage(),
                ], $e->reason === 'unavailable' ? 503 : 422);
            }
        }

        if ($employee->face_photo) {
            Storage::disk('public')->delete($employee->face_photo);
        }

        $employee->update([
            'face_embedding' => $embeddings,
            'face_photo' => $request->file('photos')[0]->store('employees/faces', 'public'),
            'face_registered_at' => now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Wajah pegawai berhasil didaftarkan (' . count($embeddings) . ' foto).',
            'data' => $employee->fresh(),
        ]);
    }
}
