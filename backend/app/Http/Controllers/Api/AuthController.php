<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;

class AuthController extends Controller
{
    public function login(Request $request)
    {
        // Admin login dengan email, pegawai login dengan employee_number.
        $validated = $request->validate([
            'email' => 'nullable|required_without:employee_number|email',
            'employee_number' => 'nullable|required_without:email|string',
            'password' => 'required|string',
        ]);

        if (!empty($validated['email'])) {
            $user = User::where('email', $validated['email'])->first();
        } else {
            $user = User::whereHas('employee', fn ($q) => $q->where('employee_number', $validated['employee_number']))->first();
        }

        if (!$user || !Hash::check($validated['password'], $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'Email/ID Pegawai atau password salah.',
            ], 401);
        }

        $employee = $user->employee;

        // Pegawai nonaktif tidak boleh login.
        if ($user->role !== 'admin' && (!$employee || $employee->status !== 'active')) {
            return response()->json([
                'success' => false,
                'message' => 'Akun pegawai tidak aktif. Hubungi admin.',
            ], 403);
        }

        $token = $user->createToken('aptiva-' . ($user->role === 'admin' ? 'web' : 'mobile'))->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login berhasil.',
            'data' => [
                'user' => [
                    'id' => $user->id,
                    'name' => $user->name,
                    'email' => $user->email,
                    'role' => $user->role,
                    'employee' => $employee,
                ],
                'token' => $token,
            ],
        ]);
    }

    public function me(Request $request)
    {
        return response()->json(['success' => true, 'data' => $this->payload($request->user())]);
    }

    // Pegawai mengubah nama, nomor telepon, dan foto profil miliknya sendiri.
    // (Foto profil ini TIDAK mengubah data wajah untuk presensi; itu hanya admin.)
    public function updateProfile(Request $request)
    {
        $user = $request->user();
        $employee = $user->employee;

        if (!$employee) {
            return response()->json(['success' => false, 'message' => 'Akun belum terhubung dengan pegawai.'], 403);
        }

        $v = $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'phone' => 'sometimes|nullable|string|max:20',
            'photo' => 'sometimes|nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
        ]);

        if ($request->hasFile('photo')) {
            if ($employee->photo) {
                Storage::disk('public')->delete($employee->photo);
            }
            $v['photo'] = $request->file('photo')->store('employees/photos', 'public');
        }

        $employee->update($v);

        if (isset($v['name'])) {
            $user->update(['name' => $v['name']]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Profil berhasil diperbarui.',
            'data' => $this->payload($user->fresh()),
        ]);
    }

    // Alias: route versi lama memanggil updateMe
    public function updateMe(Request $request)
    {
        return $this->updateProfile($request);
    }

    private function payload(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => $user->role,
            'employee' => $user->employee,
        ];
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['success' => true, 'message' => 'Logout berhasil.']);
    }
}
