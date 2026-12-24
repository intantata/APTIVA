
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('leave_requests', function (Blueprint $table) {
            $table->id();

            // Relasi dengan pegawai
            $table->foreignId('employee_id')
                ->constrained('employees')
                ->cascadeOnDelete();

            // Informasi pengajuan
            $table->string('type');
            $table->date('start_date');
            $table->date('end_date');
            $table->text('reason');

            // Status pengajuan
            $table->enum('status', [
                'Menunggu',
                'Disetujui',
                'Ditolak',
            ])->default('Menunggu');

            // Catatan dari administrator
            $table->text('admin_note')->nullable();

            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('leave_requests');
    }
};
