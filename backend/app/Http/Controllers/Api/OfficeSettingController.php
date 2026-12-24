<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\OfficeSetting;
use Illuminate\Http\Request;

/**
 * Lokasi presensi yang diizinkan (boleh lebih dari satu: kampus, kost, dst).
 * Pegawai sah presensi bila berada di radius SALAH SATU lokasi.
 */
class OfficeSettingController extends Controller
{
    public function index()
    {
        return response()->json(['success' => true, 'data' => OfficeSetting::orderBy('id')->get()]);
    }

    public function store(Request $request)
    {
        $office = OfficeSetting::create($this->validated($request));

        return response()->json(['success' => true, 'message' => 'Lokasi presensi ditambahkan.', 'data' => $office], 201);
    }

    public function update(Request $request, $id)
    {
        $office = OfficeSetting::findOrFail($id);
        $office->update($this->validated($request));

        return response()->json(['success' => true, 'message' => 'Lokasi presensi diperbarui.', 'data' => $office]);
    }

    public function destroy($id)
    {
        OfficeSetting::findOrFail($id)->delete();

        return response()->json(['success' => true, 'message' => 'Lokasi presensi dihapus.']);
    }

    private function validated(Request $request): array
    {
        return $request->validate([
            'name' => 'required|string|max:100',
            'latitude' => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
            'radius_m' => 'required|integer|min:10|max:5000',
            'tolerance_minutes' => 'sometimes|integer|min:0|max:240',
        ]);
    }
}
