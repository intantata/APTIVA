<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Announcement;
use App\Models\Employee;
use Illuminate\Http\Request;

class AnnouncementController extends Controller
{
    public function index(Request $request)
    {
        $query = Announcement::with('employee')->latest();

        // Pegawai hanya melihat pesan untuk semua atau untuk dirinya
        if ($request->user()->role !== 'admin') {
            $id = Employee::where('user_id', $request->user()->id)->value('id');
            $query->where(fn ($q) => $q->whereNull('employee_id')->orWhere('employee_id', $id));
        }

        return response()->json(['success' => true, 'data' => $query->get()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'title' => ['required', 'string', 'max:150'],
            'message' => ['required', 'string'],
            'employee_id' => ['nullable', 'exists:employees,id'],
        ]);

        return response()->json(['success' => true, 'data' => Announcement::create($data)], 201);
    }

    public function destroy($id)
    {
        Announcement::findOrFail($id)->delete();

        return response()->json(['success' => true]);
    }
}
