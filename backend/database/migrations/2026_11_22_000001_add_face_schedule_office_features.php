<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Aman dijalankan ulang: setiap kolom/tabel dicek dulu sebelum dibuat.
 * (Indeks unik employee_id+date di attendances sudah ada dari migrasi aslimu, jadi tidak dibuat lagi.)
 */
return new class extends Migration
{
    public function up(): void
    {
        // --- employees ---
        Schema::table('employees', function (Blueprint $t) {
            if (!Schema::hasColumn('employees', 'face_embedding')) {
                $t->longText('face_embedding')->nullable();
            }
            if (!Schema::hasColumn('employees', 'face_photo')) {
                $t->string('face_photo')->nullable();
            }
            if (!Schema::hasColumn('employees', 'face_registered_at')) {
                $t->timestamp('face_registered_at')->nullable();
            }
        });

        // --- attendances ---
        Schema::table('attendances', function (Blueprint $t) {
            if (!Schema::hasColumn('attendances', 'check_in_photo')) {
                $t->string('check_in_photo')->nullable();
            }
            if (!Schema::hasColumn('attendances', 'check_out_photo')) {
                $t->string('check_out_photo')->nullable();
            }
            if (!Schema::hasColumn('attendances', 'check_in_lat')) {
                $t->decimal('check_in_lat', 10, 7)->nullable();
            }
            if (!Schema::hasColumn('attendances', 'check_in_lng')) {
                $t->decimal('check_in_lng', 10, 7)->nullable();
            }
            if (!Schema::hasColumn('attendances', 'check_out_lat')) {
                $t->decimal('check_out_lat', 10, 7)->nullable();
            }
            if (!Schema::hasColumn('attendances', 'check_out_lng')) {
                $t->decimal('check_out_lng', 10, 7)->nullable();
            }
            if (!Schema::hasColumn('attendances', 'face_score')) {
                $t->float('face_score')->nullable();
            }
            if (!Schema::hasColumn('attendances', 'late_minutes')) {
                $t->unsignedSmallInteger('late_minutes')->default(0);
            }
        });

        // --- tabel baru ---
        if (!Schema::hasTable('schedules')) {
            Schema::create('schedules', function (Blueprint $t) {
                $t->id();
                $t->foreignId('employee_id')->constrained()->cascadeOnDelete();
                $t->string('type')->default('Reguler');   // Reguler / Shift
                $t->string('shift_name')->nullable();
                $t->time('start_time');
                $t->time('end_time');
                $t->string('days')->nullable();            // "Sen,Sel,Rab"
                $t->date('date')->nullable();              // jadwal khusus tanggal tertentu
                $t->text('note')->nullable();
                $t->timestamps();
            });
        }

        if (!Schema::hasTable('face_attempts')) {
            Schema::create('face_attempts', function (Blueprint $t) {
                $t->id();
                $t->foreignId('employee_id')->constrained()->cascadeOnDelete();
                $t->string('photo')->nullable();
                $t->float('score')->nullable();
                $t->string('reason');
                $t->timestamps();
            });
        }

        if (!Schema::hasTable('office_settings')) {
            Schema::create('office_settings', function (Blueprint $t) {
                $t->id();
                $t->string('name')->default('Kantor');
                $t->decimal('latitude', 10, 7);
                $t->decimal('longitude', 10, 7);
                $t->unsignedInteger('radius_m')->default(100);
                $t->unsignedSmallInteger('tolerance_minutes')->default(15);
                $t->timestamps();
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('office_settings');
        Schema::dropIfExists('face_attempts');
        Schema::dropIfExists('schedules');

        $dropIfExists = function (string $table, array $cols) {
            $existing = array_values(array_filter($cols, fn ($c) => Schema::hasColumn($table, $c)));
            if ($existing) {
                Schema::table($table, fn (Blueprint $t) => $t->dropColumn($existing));
            }
        };

        $dropIfExists('attendances', ['check_in_photo', 'check_out_photo', 'check_in_lat', 'check_in_lng',
            'check_out_lat', 'check_out_lng', 'face_score', 'late_minutes']);
        $dropIfExists('employees', ['face_embedding', 'face_photo', 'face_registered_at']);
    }
};
