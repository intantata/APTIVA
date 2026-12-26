import { useCallback, useEffect, useMemo, useState } from "react";
import {
  AlertCircle, Bell, Building2, CalendarDays, Check, CheckCircle2, ChevronRight,
  Clock3, Download, FileText, History, KeyRound, LayoutDashboard, Lock, LogOut,
  Mail, Menu, Moon, Pencil, Plus, RefreshCw, Search, ShieldCheck, Sun, Trash2,
  UserCheck, UserX, Users, X,
} from "lucide-react";
import {
  Area, AreaChart, Bar, BarChart, CartesianGrid, Cell, Pie, PieChart,
  ResponsiveContainer, Tooltip, XAxis, YAxis,
} from "recharts";
import "./App.css";
import "./App.extra.css";
import Announcements from "./Announcements";

/* =========================================================
   KONFIGURASI
   ========================================================= */

const API_URL = "http://127.0.0.1:8000/api";
const TOKEN_KEY = "aptiva_token";
const LOGIN_AT_KEY = "aptiva_login_at";

// Sesuaikan dengan routes Laravel kamu.
// Jika endpoint belum ada (404), data disimpan sementara di browser (localStorage).
const ENDPOINTS = {
  employees: "/employees",
  attendances: "/attendances",
  leaves: "/leaves",
  schedules: "/schedules",
};

const LIST_KEYS = {
  employees: ["employees"],
  attendances: ["attendances", "attendance"],
  leaves: ["leaves", "leave_requests"],
  schedules: ["schedules"],
};

const EMPTY_DATA = { employees: [], attendances: [], leaves: [], schedules: [] };

// Cadangan jika server tidak mengirim late_minutes. Server menghitung dari jadwal & toleransi.
const WORK_START = "08:00";
const DAYS = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"];
const WEEKDAYS = DAYS.slice(0, 5);
const REGULAR_HOURS = ["08:00", "17:00"];
const SHIFTS = { Pagi: ["07:00", "15:00"], Siang: ["15:00", "23:00"], Malam: ["23:00", "07:00"] };
const STATUSES = ["Hadir", "Terlambat", "Izin", "Tidak Hadir"];
// Kode status yang disimpan di database Laravel (kolom attendances.status)
const STATUS_API = { Hadir: "hadir", Terlambat: "terlambat", Izin: "izin", "Tidak Hadir": "tidak_hadir" };
const LEAVE_TYPES = ["Cuti Tahunan", "Cuti Sakit", "Izin Pribadi", "Cuti Melahirkan", "Cuti Penting"];
const DEFAULT_DEPARTMENTS = ["Operasional", "Keamanan", "Kebersihan", "Teknik", "Administrasi", "Front Office","Housekeeping","Food & Beverage","Human Resources"];

const PILL = {
  Hadir: "st-hadir", Terlambat: "st-terlambat", Izin: "st-izin", "Tidak Hadir": "st-absen",
  Bertugas: "st-bertugas", Selesai: "st-selesai", "Belum Presensi": "st-muted",
  Menunggu: "st-terlambat", Disetujui: "st-hadir", Ditolak: "st-absen",
  Reguler: "st-bertugas", Shift: "st-izin",
};

/* =========================================================
   HELPER: API, TANGGAL, NORMALISASI DATA
   ========================================================= */

async function apiFetch(path, options = {}, token = sessionStorage.getItem(TOKEN_KEY)) {
  const response = await fetch(`${API_URL}${path}`, {
    ...options,
    headers: {
      Accept: "application/json",
      ...(options.body instanceof FormData ? {} : { "Content-Type": "application/json" }),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...options.headers,
    },
  });

  const raw = await response.text();
  let data = {};
  try {
    data = raw ? JSON.parse(raw) : {};
  } catch {
    data = { message: raw };
  }

  if (!response.ok) {
    const errors = data.errors ? Object.values(data.errors).flat().join(" ") : "";
    const error = new Error(errors || data.message || `Permintaan gagal (${response.status})`);
    error.status = response.status;
    throw error;
  }

  return data;
}

function listFrom(payload, keys = []) {
  if (Array.isArray(payload)) return payload;
  if (Array.isArray(payload?.data)) return payload.data;
  if (Array.isArray(payload?.data?.data)) return payload.data.data;
  for (const key of keys) {
    if (Array.isArray(payload?.[key])) return payload[key];
    if (Array.isArray(payload?.data?.[key])) return payload.data[key];
  }
  return [];
}

const getToken = (p) =>
  p?.token || p?.access_token || p?.data?.token || p?.data?.access_token || p?.plainTextToken || p?.data?.plainTextToken;
// /user di Laravel Sanctum mengembalikan objek user langsung (tanpa pembungkus "data")
const getUser = (p) => p?.user || p?.data?.user || p?.data || (p?.email ? p : null);

const localStore = {
  read(key) {
    try {
      return JSON.parse(localStorage.getItem(`aptiva_local_${key}`)) || [];
    } catch {
      return [];
    }
  },
  write(key, list) {
    try {
      localStorage.setItem(`aptiva_local_${key}`, JSON.stringify(list));
    } catch {
      /* abaikan jika storage penuh / diblokir */
    }
  },
};

const uid = () => `local-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
const pad = (n) => String(n).padStart(2, "0");
const localISO = (d = new Date()) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const addDays = (d, n) => {
  const x = new Date(d);
  x.setDate(x.getDate() + n);
  return x;
};
const parseISO = (iso) => {
  const [y, m, d] = iso.split("-").map(Number);
  return new Date(y, m - 1, d);
};
const isISO = (v) => /^\d{4}-\d{2}-\d{2}$/.test(String(v || ""));

function toISODate(value) {
  if (!value) return "";
  const s = String(value);
  if (/^\d{4}-\d{2}-\d{2}( |$)/.test(s)) return s.slice(0, 10);
  const d = new Date(s);
  return Number.isNaN(d.getTime()) ? s.slice(0, 10) : localISO(d);
}

const fmtDate = (iso) =>
  isISO(iso) ? parseISO(iso).toLocaleDateString("id-ID", { day: "2-digit", month: "short", year: "numeric" }) : "—";
const fmtLong = (iso) =>
  parseISO(iso).toLocaleDateString("id-ID", { weekday: "long", day: "numeric", month: "long", year: "numeric" });
const fmtMonth = (ym) => {
  const [y, m] = ym.split("-").map(Number);
  return new Date(y, m - 1, 1).toLocaleDateString("id-ID", { month: "long", year: "numeric" });
};
const shiftMonth = (ym, delta) => {
  const [y, m] = ym.split("-").map(Number);
  const d = new Date(y, m - 1 + delta, 1);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}`;
};
const daysBetween = (a, b) =>
  isISO(a) && isISO(b) ? Math.round((parseISO(b) - parseISO(a)) / 86400000) + 1 : null;

const pickTime = (v) => {
  const m = String(v ?? "").match(/(\d{2}):(\d{2})/);
  return m ? `${m[1]}:${m[2]}` : "";
};
const toMinutes = (t) => {
  const [h, m] = t.split(":").map(Number);
  return h * 60 + m;
};
const lateMinutes = (checkIn) => (checkIn ? Math.max(0, toMinutes(checkIn) - toMinutes(WORK_START)) : 0);
const lateOf = (r) => r.lateMin || lateMinutes(r.checkIn);
const fmtMinutes = (n) => (n >= 60 ? `${Math.floor(n / 60)}j ${n % 60}m` : `${n}m`);
const workDuration = (a, b) => {
  if (!a || !b) return "—";
  let diff = toMinutes(b) - toMinutes(a);
  if (diff < 0) diff += 1440;
  return `${Math.floor(diff / 60)}j ${diff % 60}m`;
};

// Urutan pengecekan penting: "Tidak Hadir" mengandung kata "hadir",
// jadi harus dicek lebih dulu agar tidak terbaca sebagai "Hadir".
function getStatus(value) {
  const t = String(value || "").toLowerCase();
  if (/(tidak|alpha|alpa|absen)/.test(t)) return "Tidak Hadir";
  if (/(terlambat|late)/.test(t)) return "Terlambat";
  if (/(izin|permit|sakit|sick|cuti|leave)/.test(t)) return "Izin";
  if (/(hadir|present|success|on_time|ontime)/.test(t)) return "Hadir";
  return "";
}

function getLeaveStatus(value) {
  const t = String(value || "").toLowerCase();
  if (/(setuju|approve|accept)/.test(t)) return "Disetujui";
  if (/(tolak|reject|deny|declin)/.test(t)) return "Ditolak";
  return "Menunggu";
}

const normEmployee = (e) => ({
  id: e.id,
  employeeCode: e.employee_number || e.employee?.employee_number || e.employee_code || e.employeeCode || e.nip || "",
  name: e.name || e.full_name || "—",
  email: e.email || "",
  phone: e.phone || e.phone_number || "",
  position: e.position || e.job_title || e.jabatan || "Pegawai",
  department: e.department?.name || (typeof e.department === "string" ? e.department : "") || e.departemen || "Umum",
});

const normAttendance = (a) => {
  const checkIn = pickTime(a.check_in || a.clock_in || a.time_in);
  return {
    id: a.id,
    employeeId: a.employee_id ?? a.employee?.id ?? a.user_id,
    name: a.employee?.name || a.employee_name || a.name || "",
    date: toISODate(a.date || a.attendance_date || a.created_at),
    checkIn,
    checkOut: pickTime(a.check_out || a.clock_out || a.time_out),
    lateMin: Number(a.late_minutes) || 0,
    status: getStatus(a.status || a.attendance_status) || (checkIn ? "Hadir" : "Tidak Hadir"),
  };
};

const normLeave = (l) => ({
  id: l.id,
  employeeId: l.employee_id ?? l.employee?.id,
  name: l.employee?.name || l.employee_name || "",
  type: l.type || l.leave_type || l.jenis || "Cuti Tahunan",
  startDate: toISODate(l.start_date || l.from_date || l.start),
  endDate: toISODate(l.end_date || l.to_date || l.end),
  reason: l.reason || l.alasan || l.description || "",
  status: getLeaveStatus(l.status),
});

const normSchedule = (s) => ({
  id: s.id,
  employeeId: s.employee_id ?? s.employee?.id,
  name: s.employee?.name || s.employee_name || "",
  kind: /shift/i.test(s.type || s.kind || "") ? "Shift" : "Reguler",
  shift: s.shift_name || s.shift || "",
  start: pickTime(s.start_time || s.start),
  end: pickTime(s.end_time || s.end),
  days: Array.isArray(s.days) ? s.days : String(s.days || "").split(",").map((x) => x.trim()).filter(Boolean),
  date: toISODate(s.date),
  note: s.note || s.notes || "",
});

const NORMALIZE = { employees: normEmployee, attendances: normAttendance, leaves: normLeave, schedules: normSchedule };

// Bentuk data yang dikirim ke Laravel. Ubah nama field di sini jika berbeda.
const TO_PAYLOAD = {
  employees: (v) => ({
    employee_number: v.employeeCode, name: v.name, email: v.email, phone: v.phone, position: v.position, department: v.department,
    // Kata sandi hanya dikirim jika diisi, agar edit data tidak menimpa sandi lama
    ...(v.password ? { password: v.password } : {}),
  }),
  attendances: (v) => ({
    employee_id: v.employeeId, date: v.date, check_in: v.checkIn || null, check_out: v.checkOut || null, status: STATUS_API[v.status] || v.status,
  }),
  leaves: (v) => ({
    employee_id: v.employeeId, type: v.type, start_date: v.startDate, end_date: v.endDate, reason: v.reason, status: v.status,
  }),
  schedules: (v) => ({
    employee_id: v.employeeId, type: v.kind, shift_name: v.shift || null, start_time: v.start, end_time: v.end,
    days: (v.days || []).join(","), date: v.date || null, note: v.note,
  }),
};

function tally(rows) {
  const t = { Hadir: 0, Terlambat: 0, Izin: 0, "Tidak Hadir": 0 };
  rows.forEach((r) => {
    if (t[r.status] !== undefined) t[r.status] += 1;
  });
  return t;
}

function delta(now, prev, goodWhenUp = true) {
  if (!now && !prev) return null;
  const d = now - prev;
  return {
    text: `${d > 0 ? "+" : ""}${d} vs kemarin`,
    cls: d === 0 ? "neutral" : (d > 0) === goodWhenUp ? "positive" : "negative",
  };
}

function downloadCSV(rows, filename) {
  const csv = rows
    .map((row) => row.map((value) => `"${String(value ?? "").replaceAll('"', '""')}"`).join(","))
    .join("\r\n");
  const blob = new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  URL.revokeObjectURL(url);
}

const opts = (list) => list.map((v) => (typeof v === "string" ? { value: v, label: v } : v));

function scheduleDerive(v, changed) {
  if (changed === "kind") {
    return v.kind === "Shift"
      ? { shift: "Pagi", start: SHIFTS.Pagi[0], end: SHIFTS.Pagi[1], days: [], date: v.date }
      : { shift: "", start: REGULAR_HOURS[0], end: REGULAR_HOURS[1], days: WEEKDAYS, date: "" };
  }
  if (changed === "shift" && SHIFTS[v.shift]) return { start: SHIFTS[v.shift][0], end: SHIFTS[v.shift][1] };
  return {};
}

/* =========================================================
   KOMPONEN KECIL
   ========================================================= */

function Avatar({ name, index = 0 }) {
  return <span className={`cell-avatar bg-palette-${index % 4}`}>{(name || "?").charAt(0).toUpperCase()}</span>;
}

function Person({ name, sub, index = 0 }) {
  return (
    <div className="user-profile-cell">
      <Avatar name={name} index={index} />
      <div className="cell-stack">
        <strong>{name}</strong>
        {sub && <small>{sub}</small>}
      </div>
    </div>
  );
}

function StatusPill({ status }) {
  return <span className={`pill-status ${PILL[status] || "st-muted"}`}>{status}</span>;
}

function EmptyBox({ text }) {
  return <div className="table-empty-box">{text}</div>;
}

function PageHeading({ title, sub, children }) {
  return (
    <div className="page-heading-bar">
      <div>
        <h1>{title}</h1>
        {sub && <p className="page-sub">{sub}</p>}
      </div>
      <div className="actions-right">{children}</div>
    </div>
  );
}

function StatCard({ tone, icon: Icon, label, value, hint, badge }) {
  return (
    <div className={`stat-card-row ${tone}`}>
      <div className="ico-box"><Icon size={22} /></div>
      <div className="stat-info">
        <small>{label}</small>
        <h3>{value}</h3>
        {hint && <small className="stat-hint">{hint}</small>}
      </div>
      {badge && <span className={`trend-badge ${badge.cls}`}>{badge.text}</span>}
    </div>
  );
}

function Tabs({ value, onChange, items }) {
  return (
    <div className="tab-bar" role="tablist">
      {items.map((t) => (
        <button
          key={t.id}
          role="tab"
          aria-selected={value === t.id}
          className={`tab-btn ${value === t.id ? "active" : ""}`}
          onClick={() => onChange(t.id)}
        >
          <t.icon size={16} />
          {t.label}
          {t.count !== undefined && <span className="tab-count">{t.count}</span>}
        </button>
      ))}
    </div>
  );
}

function Chips({ value, onChange, items }) {
  return (
    <div className="chip-row">
      {items.map((c) => (
        <button
          key={c.id}
          type="button"
          className={`chip ${value === c.id ? "active" : ""}`}
          onClick={() => onChange(c.id)}
        >
          {c.label}
          {c.count !== undefined && <span>{c.count}</span>}
        </button>
      ))}
    </div>
  );
}

function RowActions({ onEdit, onDelete, children }) {
  return (
    <div className="table-actions">
      {children}
      <button className="icon-btn-sm" title="Edit" onClick={onEdit}><Pencil size={15} /></button>
      <button className="icon-btn-sm danger" title="Hapus" onClick={onDelete}><Trash2 size={15} /></button>
    </div>
  );
}

function Modal({ title, subtitle, onClose, children, width = 560 }) {
  useEffect(() => {
    const onKey = (e) => e.key === "Escape" && onClose();
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);

  return (
    <div className="modal-backdrop" onMouseDown={onClose}>
      <div className="modal-card" style={{ maxWidth: width }} role="dialog" aria-modal="true" onMouseDown={(e) => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <h3>{title}</h3>
            {subtitle && <p>{subtitle}</p>}
          </div>
          <button type="button" className="icon-action-btn" onClick={onClose} aria-label="Tutup"><X size={16} /></button>
        </div>
        {children}
      </div>
    </div>
  );
}

function ConfirmModal({ title, message, confirmLabel = "Ya, hapus", onConfirm, onClose }) {
  const [busy, setBusy] = useState(false);

  async function confirm() {
    setBusy(true);
    await onConfirm();
    onClose();
  }

  return (
    <Modal title={title} onClose={onClose} width={420}>
      <div className="modal-body"><p className="confirm-text">{message}</p></div>
      <div className="modal-foot">
        <button type="button" className="btn-secondary-white" onClick={onClose}>Batal</button>
        <button type="button" className="btn-main-blue btn-danger" onClick={confirm} disabled={busy}>
          {busy ? <RefreshCw size={15} className="spin" /> : confirmLabel}
        </button>
      </div>
    </Modal>
  );
}

function FormModal({ title, subtitle, fields, initial, submitLabel = "Simpan", onSubmit, onClose, derive, validate }) {
  const [values, setValues] = useState(initial);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  function change(name, value) {
    setValues((prev) => {
      const next = { ...prev, [name]: value };
      return derive ? { ...next, ...derive(next, name) } : next;
    });
  }

  async function submit(event) {
    event.preventDefault();
    const problem = validate?.(values);
    if (problem) return setError(problem);

    setSaving(true);
    setError("");
    try {
      await onSubmit(values);
      onClose();
    } catch (err) {
      setError(err.message || "Gagal menyimpan data.");
      setSaving(false);
    }
  }

  const toggleDay = (d) => {
    const current = values.days || [];
    change("days", current.includes(d) ? current.filter((x) => x !== d) : [...current, d]);
  };

  return (
    <Modal title={title} subtitle={subtitle} onClose={onClose}>
      <form onSubmit={submit}>
        <div className="modal-body">
          {error && <div className="auth-error-pill"><AlertCircle size={16} /><span>{error}</span></div>}
          <div className="form-grid">
            {fields.filter((f) => !f.showIf || f.showIf(values)).map((f) => (
              <div key={f.name} className={`field-group ${f.wide ? "wide" : ""}`}>
                <label htmlFor={`f-${f.name}`}>{f.label}</label>
                {f.type === "select" ? (
                  <select
                    id={`f-${f.name}`}
                    className="form-control"
                    required={f.required}
                    value={String(values[f.name] ?? "")}
                    onChange={(e) => change(f.name, e.target.value)}
                  >
                    <option value="">Pilih…</option>
                    {opts(f.options).map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
                  </select>
                ) : f.type === "textarea" ? (
                  <textarea
                    id={`f-${f.name}`}
                    className="form-control"
                    rows={3}
                    required={f.required}
                    value={values[f.name] ?? ""}
                    onChange={(e) => change(f.name, e.target.value)}
                  />
                ) : f.type === "days" ? (
                  <div className="chip-row">
                    {DAYS.map((d) => (
                      <button
                        key={d}
                        type="button"
                        className={`chip ${(values.days || []).includes(d) ? "active" : ""}`}
                        onClick={() => toggleDay(d)}
                      >
                        {d}
                      </button>
                    ))}
                  </div>
                ) : (
                  <input
                    id={`f-${f.name}`}
                    className="form-control"
                    type={f.type || "text"}
                    minLength={f.minLength}
                    placeholder={f.placeholder}
                    autoComplete={f.type === "password" ? "new-password" : undefined}
                    required={f.required}
                    value={values[f.name] ?? ""}
                    onChange={(e) => change(f.name, e.target.value)}
                  />
                )}
              </div>
            ))}
          </div>
        </div>
        <div className="modal-foot">
          <button type="button" className="btn-secondary-white" onClick={onClose}>Batal</button>
          <button type="submit" className="btn-main-blue" disabled={saving}>
            {saving ? <RefreshCw size={15} className="spin" /> : submitLabel}
          </button>
        </div>
      </form>
    </Modal>
  );
}

/* =========================================================
   LOGIN
   ========================================================= */

// Foto apartemen dengan zoom pelan, paralaks mengikuti kursor, dan kartu melayang
function LoginScene({ hidden }) {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const timer = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(timer);
  }, []);

  const hour = now.getHours();
  const shift = hour >= 7 && hour < 15 ? "Pagi" : hour >= 15 && hour < 23 ? "Siang" : "Malam";

  const move = (e) => {
    const box = e.currentTarget.getBoundingClientRect();
    e.currentTarget.style.setProperty("--x", ((e.clientX - box.left) / box.width - 0.5).toFixed(3));
    e.currentTarget.style.setProperty("--y", ((e.clientY - box.top) / box.height - 0.5).toFixed(3));
  };

  return (
    <div className={`login-scene ${hidden ? "private" : ""}`} onMouseMove={move}>
      <div className="scene-photo"><i /></div>
      <div className="scene-brand"><ShieldCheck size={20} /> APTIVA</div>
      <div className="scene-card card-clock">
        <strong>{now.toLocaleTimeString("id-ID", { hour: "2-digit", minute: "2-digit", second: "2-digit" })}</strong>
        <small>Shift {shift} sedang berjalan</small>
      </div>
      <div className="scene-card card-face">
        {hidden ? <Lock size={20} /> : <UserCheck size={20} />}
        <small>{hidden ? "Kata sandimu aman" : "Presensi dengan verifikasi wajah"}</small>
      </div>
      <div className="scene-text">
        <h2>Satu gedung, satu tim, satu dashboard.</h2>
        <p>Kelola pegawai, shift, dan presensi apartemen dari satu tempat.</p>
      </div>
    </div>
  );
}

function LoginScreen({ onLogin }) {
  const [passFocus, setPassFocus] = useState(false);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  async function submit(event) {
    event.preventDefault();
    setError("");
    setLoading(true);

    try {
      const result = await apiFetch("/login", { method: "POST", body: JSON.stringify({ email, password }) }, null);
      const token = getToken(result);
      if (!token) throw new Error("Token tidak ditemukan pada respons login.");
      const loggedIn = getUser(result);
      if (loggedIn?.role && loggedIn.role !== "admin") {
        apiFetch("/logout", { method: "POST" }, token).catch(() => {});
        throw new Error("Akun ini bukan administrator. Portal ini hanya untuk admin.");
      }
      sessionStorage.setItem(TOKEN_KEY, token);
      onLogin(token, loggedIn);
    } catch (err) {
      setError(err.message || "Login gagal. Periksa kembali email dan kata sandi Anda.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="admin-auth-wrapper">
      <LoginScene hidden={passFocus && !showPassword} />
      <div className="auth-card-floating">
        <div className="auth-badge-header">
          <div className="auth-shield-ico"><ShieldCheck size={26} /></div>
          <h2>Admin Portal</h2>
          <p>Masuk menggunakan kredensial administrator Anda</p>
        </div>

        {error && (
          <div className="auth-error-pill"><AlertCircle size={16} /><span>{error}</span></div>
        )}

        <form onSubmit={submit} className="auth-form-body">
          <div className="field-group">
            <label htmlFor="email">Email Administrator</label>
            <div className="field-input-box">
              <Mail size={18} className="field-ico" />
              <input id="email" type="email" placeholder="admin@aptiva.com" value={email}
                onChange={(e) => setEmail(e.target.value)} required />
            </div>
          </div>

          <div className="field-group">
            <label htmlFor="password">Kata Sandi</label>
            <div className="field-input-box">
              <Lock size={18} className="field-ico" />
              <input id="password" type={showPassword ? "text" : "password"} placeholder="••••••••••••"
                value={password} onChange={(e) => setPassword(e.target.value)} required
                onFocus={() => setPassFocus(true)} onBlur={() => setPassFocus(false)} />
              <button type="button" className="btn-pass-toggle" onClick={() => setShowPassword(!showPassword)}>
                {showPassword ? "Sembunyikan" : "Lihat"}
              </button>
            </div>
          </div>

          <button type="submit" className="btn-auth-submit" disabled={loading}>
            {loading ? <RefreshCw size={18} className="spin" /> : "Masuk ke Dashboard"}
          </button>
        </form>

        <div className="auth-footer-tag"><ShieldCheck size={14} /> Terenkripsi & Dilindungi Sistem APTIVA</div>
      </div>
    </div>
  );
}

/* =========================================================
   APLIKASI UTAMA
   ========================================================= */

export default function App() {
  const todayStr = localISO();

  const [token, setToken] = useState(() => sessionStorage.getItem(TOKEN_KEY));
  const [user, setUser] = useState(null);
  const [page, setPage] = useState("dashboard");
  const [tab, setTab] = useState("pegawai");
  const [data, setData] = useState(EMPTY_DATA);
  const [offlineKeys, setOfflineKeys] = useState([]);
  const [loading, setLoading] = useState(false);
  const [loadError, setLoadError] = useState("");
  const [sidebarOpen, setSidebarOpen] = useState(true);
  const [mobileMenu, setMobileMenu] = useState(false);
  const [darkMode, setDarkMode] = useState(false);
  const [toast, setToast] = useState(null);
  const [modal, setModal] = useState(null);

  // filter menu Pegawai
  const [deptFilter, setDeptFilter] = useState("Semua");
  const [nameQuery, setNameQuery] = useState("");
  const [scheduleKind, setScheduleKind] = useState("Semua");
  const [leaveFilter, setLeaveFilter] = useState("Semua");
  const [historyEmployee, setHistoryEmployee] = useState("");
  const [historyFrom, setHistoryFrom] = useState(() => localISO(addDays(new Date(), -6)));
  const [historyTo, setHistoryTo] = useState(() => localISO());

  // filter menu Laporan
  const [reportMonth, setReportMonth] = useState(() => localISO().slice(0, 7));
  const [reportView, setReportView] = useState("harian");
  const [reportDept, setReportDept] = useState("Semua");
  const [reportQuery, setReportQuery] = useState("");

  const { employees, attendances, leaves, schedules } = data;

  useEffect(() => {
    document.documentElement.dataset.appearance = darkMode ? "dark" : "light";
  }, [darkMode]);

  useEffect(() => {
    if (!toast) return undefined;
    const timer = setTimeout(() => setToast(null), 3500);
    return () => clearTimeout(timer);
  }, [toast]);

  const notify = (text, type = "success") => setToast({ text, type });

  const clearSession = useCallback(() => {
    sessionStorage.removeItem(TOKEN_KEY);
    sessionStorage.removeItem(LOGIN_AT_KEY);
    setToken(null);
    setUser(null);
    setData(EMPTY_DATA);
    setPage("dashboard");
  }, []);

  const loadData = useCallback(async (authToken) => {
    setLoading(true);
    setLoadError("");

    const keys = Object.keys(ENDPOINTS);
    const results = await Promise.allSettled(keys.map((k) => apiFetch(ENDPOINTS[k], {}, authToken)));

    if (results.some((r) => r.status === "rejected" && r.reason?.status === 401)) {
      clearSession();
      setLoading(false);
      return;
    }

    const next = {};
    const offline = [];
    const failed = [];

    results.forEach((r, i) => {
      const key = keys[i];
      if (r.status === "fulfilled") {
        next[key] = listFrom(r.value, LIST_KEYS[key]).map(NORMALIZE[key]);
        return;
      }
      const status = r.reason?.status;
      next[key] = localStore.read(key);
      if (status === undefined || status === 404 || status === 405) offline.push(key);
      else failed.push(key);
    });

    setData(next);
    setOfflineKeys(offline);
    if (failed.length) setLoadError(`Sebagian data gagal dimuat dari server: ${failed.join(", ")}.`);
    setLoading(false);
  }, [clearSession]);

  useEffect(() => {
    if (!token) return;
    apiFetch("/user", {}, token)
      .then((result) => {
        const me = getUser(result);
        if (me?.role && me.role !== "admin") clearSession();
        else setUser(me);
      })
      .catch((err) => {
        if (err.status === 401) clearSession();
      });
  }, [token, clearSession]);

  useEffect(() => {
    if (token) loadData(token);
  }, [token, loadData]);

  function handleLogin(authToken, authUser) {
    sessionStorage.setItem(LOGIN_AT_KEY, new Date().toISOString());
    setToken(authToken);
    setUser(authUser);
    setPage("dashboard");
  }

  async function handleLogout() {
    try {
      if (token) await apiFetch("/logout", { method: "POST" }, token);
    } catch {
      // abaikan jika endpoint logout gagal; sesi lokal tetap dihapus
    }
    clearSession();
  }

  /* ---------- Simpan / ubah / hapus (admin punya akses penuh) ---------- */

  async function persist(key, action, values, id) {
    if (offlineKeys.includes(key)) {
      const list = data[key];
      // Kata sandi tidak boleh disimpan di browser
      if (values) {
        const { password: _password, ...safe } = values;
        values = safe;
      }
      const next =
        action === "create" ? [{ ...values, id: uid() }, ...list]
        : action === "update" ? list.map((i) => (String(i.id) === String(id) ? { ...i, ...values } : i))
        : list.filter((i) => String(i.id) !== String(id));
      setData((d) => ({ ...d, [key]: next }));
      localStore.write(key, next);
      return;
    }

    const method = action === "create" ? "POST" : action === "update" ? "PUT" : "DELETE";
    try {
      await apiFetch(
        action === "create" ? ENDPOINTS[key] : `${ENDPOINTS[key]}/${id}`,
        { method, body: action === "delete" ? undefined : JSON.stringify(TO_PAYLOAD[key](values)) },
        token,
      );
    } catch (err) {
      if (err.status === 401) clearSession();
      throw err;
    }
    await loadData(token);
  }

  async function run(fn, okText) {
    try {
      await fn();
      notify(okText);
    } catch (err) {
      notify(err.message || "Terjadi kesalahan.", "error");
    }
  }

  const askDelete = (key, item, label, detail) =>
    setModal({
      type: "confirm",
      title: `Hapus ${label}?`,
      message: `${detail} Tindakan ini tidak dapat dibatalkan.`,
      onConfirm: () => run(() => persist(key, "delete", null, item.id), `${label} dihapus.`),
    });

  const setLeaveStatus = (leave, status) =>
    run(() => persist("leaves", "update", { ...leave, status }, leave.id), `Pengajuan cuti ${status.toLowerCase()}.`);

  const exportCSV = (rows, filename) => {
    if (rows.length <= 1) return notify("Tidak ada data untuk diekspor.", "error");
    downloadCSV(rows, filename);
    return notify(`${filename} berhasil diunduh.`);
  };

  /* ---------- Data turunan ---------- */

  const empMap = useMemo(() => new Map(employees.map((e) => [String(e.id), e])), [employees]);
  const nameOf = (id, fallback) => empMap.get(String(id))?.name || fallback || "—";

  const departments = useMemo(
    () => [...new Set(employees.map((e) => e.department).filter(Boolean))].sort(),
    [employees],
  );
  const departmentChoices = useMemo(() => [...new Set([...DEFAULT_DEPARTMENTS, ...departments])], [departments]);

  const byDate = useMemo(() => {
    const map = {};
    attendances.forEach((a) => {
      (map[a.date] ||= []).push(a);
    });
    return map;
  }, [attendances]);

  const yesterdayStr = localISO(addDays(new Date(), -1));
  const todayRows = byDate[todayStr] || [];
  const tToday = tally(todayRows);
  const tYesterday = tally(byDate[yesterdayStr] || []);
  const totalEmp = employees.length;
  const recordedToday = new Set(todayRows.map((r) => String(r.employeeId)));
  const notYet = employees.filter((e) => !recordedToday.has(String(e.id))).length;
  const presentToday = tToday.Hadir + tToday.Terlambat;
  const presentYesterday = tYesterday.Hadir + tYesterday.Terlambat;
  const pct = (n, base = totalEmp) => (base ? Math.round((n / base) * 100) : 0);
  const pendingLeaves = leaves.filter((l) => l.status === "Menunggu").length;

  const stateOf = (emp) => {
    const r = todayRows.find((x) => String(x.employeeId) === String(emp.id));
    if (!r) return "Belum Presensi";
    if (r.status === "Hadir" || r.status === "Terlambat") return r.checkOut ? "Selesai" : "Bertugas";
    return r.status;
  };

  const weekly = useMemo(
    () =>
      Array.from({ length: 7 }, (_, i) => {
        const d = addDays(new Date(), i - 6);
        const t = tally(byDate[localISO(d)] || []);
        return {
          day: d.toLocaleDateString("id-ID", { weekday: "short" }),
          hadir: t.Hadir,
          terlambat: t.Terlambat,
          tidak: t["Tidak Hadir"],
        };
      }),
    [byDate],
  );

  const donut = [
    { name: "Hadir", value: tToday.Hadir, color: "#2563eb" },
    { name: "Terlambat", value: tToday.Terlambat, color: "#f59e0b" },
    { name: "Izin", value: tToday.Izin, color: "#06b6d4" },
    { name: "Tidak Hadir", value: tToday["Tidak Hadir"], color: "#ef4444" },
    { name: "Belum Presensi", value: notYet, color: "#cbd5e1" },
  ];
  const donutHasData = donut.some((d) => d.value > 0);

  const onDuty = todayRows
    .filter((r) => r.status === "Hadir" || r.status === "Terlambat")
    .map((r) => {
      const e = empMap.get(String(r.employeeId));
      return {
        ...r,
        name: e?.name || r.name || "—",
        position: e?.position || "—",
        department: e?.department || "—",
        duty: r.checkOut ? "Selesai" : "Bertugas",
      };
    })
    .sort((a, b) => (a.duty === b.duty ? a.checkIn.localeCompare(b.checkIn) : a.duty === "Bertugas" ? -1 : 1));
  const dutyNow = onDuty.filter((r) => r.duty === "Bertugas").length;

  // filter bersama menu Pegawai
  const q = nameQuery.trim().toLowerCase();
  const matchesEmployee = (e) =>
    (deptFilter === "Semua" || e?.department === deptFilter) &&
    (!q || `${e?.name || ""} ${e?.position || ""} ${e?.email || ""} ${e?.employeeCode || ""}`.toLowerCase().includes(q));

  const filteredEmployees = employees.filter(matchesEmployee);

  const historyRows = attendances
    .filter((a) => {
      const e = empMap.get(String(a.employeeId));
      if (historyEmployee) {
        if (String(a.employeeId) !== historyEmployee) return false;
      } else if (!matchesEmployee(e || { name: a.name })) {
        return false;
      }
      if (historyFrom && a.date < historyFrom) return false;
      if (historyTo && a.date > historyTo) return false;
      return true;
    })
    .sort((a, b) => b.date.localeCompare(a.date) || b.checkIn.localeCompare(a.checkIn));
  const historyTally = tally(historyRows);

  const scheduleBase = schedules.filter((s) => matchesEmployee(empMap.get(String(s.employeeId)) || { name: s.name }));
  const filteredSchedules = scheduleBase.filter(
    (s) => scheduleKind === "Semua" || (scheduleKind === "Reguler" ? s.kind === "Reguler" : s.kind === "Shift" && s.shift === scheduleKind),
  );
  const scheduleCount = (kind) =>
    scheduleBase.filter((s) => (kind === "Reguler" ? s.kind === "Reguler" : s.kind === "Shift" && s.shift === kind)).length;

  const leaveBase = leaves.filter((l) => matchesEmployee(empMap.get(String(l.employeeId)) || { name: l.name }));
  const filteredLeaves = leaveBase.filter((l) => leaveFilter === "Semua" || l.status === leaveFilter);

  /* ---------- Laporan ---------- */

  const report = useMemo(() => {
    const [y, m] = reportMonth.split("-").map(Number);
    const daysInMonth = new Date(y, m, 0).getDate();
    const rq = reportQuery.trim().toLowerCase();
    const scope = employees.filter(
      (e) => (reportDept === "Semua" || e.department === reportDept) && (!rq || e.name.toLowerCase().includes(rq)),
    );
    const filtering = reportDept !== "Semua" || !!rq;
    const ids = new Set(scope.map((e) => String(e.id)));
    const rows = attendances.filter(
      (a) => a.date.startsWith(reportMonth) && (!filtering || ids.has(String(a.employeeId))),
    );

    const thisMonth = todayStr.slice(0, 7);
    const lastDay = reportMonth === thisMonth ? Number(todayStr.slice(8)) : reportMonth > thisMonth ? 0 : daysInMonth;

    let workdays = 0;
    const daily = [];
    for (let d = 1; d <= lastDay; d += 1) {
      const iso = `${reportMonth}-${pad(d)}`;
      const date = new Date(y, m - 1, d);
      const weekend = date.getDay() === 0 || date.getDay() === 6;
      if (!weekend) workdays += 1;
      const t = tally(rows.filter((r) => r.date === iso));
      daily.push({
        iso, day: d, weekend,
        label: date.toLocaleDateString("id-ID", { weekday: "long", day: "numeric", month: "short" }),
        hadir: t.Hadir, terlambat: t.Terlambat, izin: t.Izin, tidak: t["Tidak Hadir"],
        total: t.Hadir + t.Terlambat + t.Izin + t["Tidak Hadir"],
        rate: scope.length ? Math.round(((t.Hadir + t.Terlambat) / scope.length) * 100) : 0,
      });
    }

    const monthly = scope.map((e) => {
      const mine = rows.filter((r) => String(r.employeeId) === String(e.id));
      const t = tally(mine);
      return {
        id: e.id, name: e.name, position: e.position, department: e.department,
        hadir: t.Hadir, terlambat: t.Terlambat, izin: t.Izin, tidak: t["Tidak Hadir"],
        lateMin: mine.filter((r) => r.status === "Terlambat").reduce((s, r) => s + lateOf(r), 0),
        rate: workdays ? Math.min(100, Math.round(((t.Hadir + t.Terlambat) / workdays) * 100)) : 0,
      };
    });

    const late = rows
      .filter((r) => r.status === "Terlambat")
      .map((r) => {
        const e = empMap.get(String(r.employeeId));
        return { ...r, name: e?.name || r.name || "—", position: e?.position || "—", minutes: lateOf(r) };
      })
      .sort((a, b) => b.date.localeCompare(a.date) || b.minutes - a.minutes);

    const totals = tally(rows);
    const rate = scope.length && workdays
      ? Math.min(100, Math.round(((totals.Hadir + totals.Terlambat) / (workdays * scope.length)) * 100))
      : 0;

    return { scope, daily, monthly, late, totals, rate, workdays };
  }, [reportMonth, reportDept, reportQuery, employees, attendances, empMap, todayStr]);

  /* ---------- Export ---------- */

  const exportEmployees = () =>
    exportCSV(
      [["Nomor Induk", "Nama", "Jabatan", "Departemen", "Email", "Telepon"],
        ...filteredEmployees.map((e) => [e.employeeCode, e.name, e.position, e.department, e.email, e.phone])],
      "aptiva-pegawai.csv",
    );

  const exportHistory = () =>
    exportCSV(
      [["Tanggal", "Pegawai", "Jabatan", "Jam Masuk", "Jam Keluar", "Durasi", "Status"],
        ...historyRows.map((a) => [
          a.date, nameOf(a.employeeId, a.name), empMap.get(String(a.employeeId))?.position || "",
          a.checkIn, a.checkOut, workDuration(a.checkIn, a.checkOut), a.status,
        ])],
      `aptiva-riwayat-presensi-${historyFrom || "semua"}_${historyTo || "semua"}.csv`,
    );

  const exportReport = () => {
    if (reportView === "harian") {
      exportCSV(
        [["Tanggal", "Hari", "Hadir", "Terlambat", "Izin", "Tidak Hadir", "Total Tercatat", "% Kehadiran"],
          ...report.daily.map((d) => [d.iso, d.label, d.hadir, d.terlambat, d.izin, d.tidak, d.total, `${d.rate}%`])],
        `aptiva-laporan-harian-${reportMonth}.csv`,
      );
    } else if (reportView === "bulanan") {
      exportCSV(
        [["Pegawai", "Jabatan", "Departemen", "Hadir", "Terlambat", "Izin", "Tidak Hadir", "Total Terlambat (menit)", "% Kehadiran"],
          ...report.monthly.map((r) => [r.name, r.position, r.department, r.hadir, r.terlambat, r.izin, r.tidak, r.lateMin, `${r.rate}%`])],
        `aptiva-laporan-bulanan-${reportMonth}.csv`,
      );
    } else {
      exportCSV(
        [["Tanggal", "Pegawai", "Jabatan", "Jam Masuk", "Terlambat (menit)"],
          ...report.late.map((r) => [r.date, r.name, r.position, r.checkIn, r.minutes])],
        `aptiva-keterlambatan-${reportMonth}.csv`,
      );
    }
  };

  if (!token) return <LoginScreen onLogin={handleLogin} />;

  /* =========================================================
     FORM (modal) — dipakai untuk tambah & edit
     ========================================================= */

  const employeeOptions = employees.map((e) => ({ value: String(e.id), label: `${e.name} — ${e.position}` }));

  function renderModal() {
    if (!modal) return null;
    const close = () => setModal(null);
    const item = modal.item;
    const withId = (v) => ({ ...v, employeeId: String(v.employeeId ?? "") });

    if (modal.type === "confirm") return <ConfirmModal {...modal} onClose={close} />;

    if (modal.type === "employee") {
      return (
        <FormModal
          title={item ? "Edit pegawai" : "Tambah pegawai"}
          subtitle="Data ini tampil di direktori pegawai dan laporan."
          fields={[
            { name: "employeeCode", label: "Nomor induk pegawai", placeholder: "APT003", required: true },
            { name: "name", label: "Nama lengkap", required: true },
            { name: "email", label: "Email", type: "email" },
            { name: "phone", label: "Nomor telepon", type: "tel" },
            { name: "position", label: "Jabatan", required: true },
            { name: "department", label: "Departemen", type: "select", options: departmentChoices, required: true },
            {
              name: "password", type: "password", wide: true, minLength: 8, required: !item,
              label: item ? "Kata sandi baru (kosongkan jika tidak diubah)" : "Kata sandi awal (untuk login aplikasi)",
              placeholder: "Minimal 8 karakter",
            },
          ]}
          initial={item ? { ...item, password: "" } : { employeeCode: "", name: "", email: "", phone: "", position: "", department: "", password: "" }}
          validate={(v) => {
            const code = v.employeeCode.trim().toUpperCase();
            if (!code) return "Nomor induk pegawai wajib diisi.";
            const used = employees.some((e) => String(e.id) !== String(item?.id) && (e.employeeCode || "").toUpperCase() === code);
            return used ? `Nomor induk ${code} sudah dipakai pegawai lain.` : "";
          }}
          submitLabel={item ? "Simpan perubahan" : "Tambah pegawai"}
          onClose={close}
          onSubmit={async (v) => {
            const values = { ...v, employeeCode: v.employeeCode.trim().toUpperCase() };
            await persist("employees", item ? "update" : "create", values, item?.id);
            notify(item ? "Data pegawai diperbarui." : "Pegawai ditambahkan.");
          }}
        />
      );
    }

    if (modal.type === "attendance") {
      return (
        <FormModal
          title={item ? "Edit presensi" : "Tambah presensi"}
          subtitle="Admin dapat mengoreksi atau menambah presensi secara manual."
          fields={[
            { name: "employeeId", label: "Pegawai", type: "select", options: employeeOptions, required: true, wide: true },
            { name: "date", label: "Tanggal", type: "date", required: true },
            { name: "status", label: "Status", type: "select", options: STATUSES, required: true },
            { name: "checkIn", label: "Jam masuk", type: "time" },
            { name: "checkOut", label: "Jam keluar", type: "time" },
          ]}
          initial={item ? withId(item) : { employeeId: historyEmployee, date: todayStr, checkIn: "", checkOut: "", status: "Hadir" }}
          submitLabel={item ? "Simpan perubahan" : "Tambah presensi"}
          onClose={close}
          onSubmit={async (v) => {
            await persist("attendances", item ? "update" : "create", v, item?.id);
            notify(item ? "Presensi diperbarui." : "Presensi ditambahkan.");
          }}
        />
      );
    }

    if (modal.type === "leave") {
      return (
        <FormModal
          title={item ? "Edit pengajuan cuti" : "Tambah pengajuan cuti"}
          subtitle="Pengajuan dari pegawai muncul di sini untuk disetujui atau ditolak."
          fields={[
            { name: "employeeId", label: "Pegawai", type: "select", options: employeeOptions, required: true, wide: true },
            { name: "type", label: "Jenis cuti", type: "select", options: LEAVE_TYPES, required: true },
            { name: "status", label: "Status", type: "select", options: ["Menunggu", "Disetujui", "Ditolak"], required: true },
            { name: "startDate", label: "Mulai", type: "date", required: true },
            { name: "endDate", label: "Selesai", type: "date", required: true },
            { name: "reason", label: "Alasan", type: "textarea", wide: true, required: true },
          ]}
          initial={item ? withId(item) : { employeeId: "", type: "Cuti Tahunan", status: "Menunggu", startDate: todayStr, endDate: todayStr, reason: "" }}
          validate={(v) => (v.endDate < v.startDate ? "Tanggal selesai tidak boleh sebelum tanggal mulai." : "")}
          submitLabel={item ? "Simpan perubahan" : "Tambah pengajuan"}
          onClose={close}
          onSubmit={async (v) => {
            await persist("leaves", item ? "update" : "create", v, item?.id);
            notify(item ? "Pengajuan cuti diperbarui." : "Pengajuan cuti ditambahkan.");
          }}
        />
      );
    }

    if (modal.type === "schedule") {
      return (
        <FormModal
          title={item ? "Edit jadwal" : "Tambah jadwal"}
          subtitle="Pilih jadwal reguler untuk hari kerja tetap, atau shift untuk tanggal tertentu."
          fields={[
            { name: "employeeId", label: "Pegawai", type: "select", options: employeeOptions, required: true, wide: true },
            { name: "kind", label: "Tipe jadwal", type: "select", options: ["Reguler", "Shift"], required: true },
            { name: "shift", label: "Shift", type: "select", options: Object.keys(SHIFTS), required: true, showIf: (v) => v.kind === "Shift" },
            { name: "date", label: "Tanggal shift", type: "date", required: true, showIf: (v) => v.kind === "Shift" },
            { name: "days", label: "Hari kerja", type: "days", wide: true, showIf: (v) => v.kind === "Reguler" },
            { name: "start", label: "Jam mulai", type: "time", required: true },
            { name: "end", label: "Jam selesai", type: "time", required: true },
            { name: "note", label: "Catatan", type: "textarea", wide: true },
          ]}
          initial={item ? withId(item) : { employeeId: "", kind: "Reguler", shift: "", date: "", days: WEEKDAYS, start: REGULAR_HOURS[0], end: REGULAR_HOURS[1], note: "" }}
          derive={scheduleDerive}
          validate={(v) => (v.kind === "Reguler" && !(v.days || []).length ? "Pilih minimal satu hari kerja." : "")}
          submitLabel={item ? "Simpan perubahan" : "Tambah jadwal"}
          onClose={close}
          onSubmit={async (v) => {
            await persist("schedules", item ? "update" : "create", v, item?.id);
            notify(item ? "Jadwal diperbarui." : "Jadwal ditambahkan.");
          }}
        />
      );
    }

    return null;
  }

  /* =========================================================
     HALAMAN
     ========================================================= */

  const tooltipStyle = {
    background: "var(--bg-panel)",
    border: "1px solid var(--border-color)",
    borderRadius: 12,
    fontSize: 12,
    color: "var(--text-main)",
  };
  const axisTick = { fill: "var(--text-sub)", fontSize: 12 };

  const renderDashboard = () => (
    <>
      <PageHeading title="Dashboard Utama" sub="Pantau kehadiran pegawai apartemen hari ini">
        <span className="pill-date"><CalendarDays size={15} />{fmtLong(todayStr)}</span>
        <button className="btn-main-blue" onClick={() => loadData(token)}>
          <RefreshCw size={15} className={loading ? "spin" : ""} /> Muat ulang
        </button>
      </PageHeading>

      <div className="stats-grid-5">
        <StatCard tone="blue" icon={Users} label="Total Pegawai" value={totalEmp} hint={`${departments.length} departemen`} />
        <StatCard tone="green" icon={UserCheck} label="Total Kehadiran" value={presentToday}
          hint={`${pct(presentToday)}% dari seluruh pegawai`} badge={delta(presentToday, presentYesterday, true)} />
        <StatCard tone="slate" icon={Clock3} label="Belum Presensi" value={notYet} hint={`${pct(notYet)}% dari seluruh pegawai`} />
        <StatCard tone="orange" icon={AlertCircle} label="Terlambat" value={tToday.Terlambat}
          hint="Menurut jadwal & toleransi" badge={delta(tToday.Terlambat, tYesterday.Terlambat, false)} />
        <StatCard tone="red" icon={UserX} label="Tidak Hadir" value={tToday["Tidak Hadir"]}
          hint={`${tToday.Izin} izin / sakit`} badge={delta(tToday["Tidak Hadir"], tYesterday["Tidak Hadir"], false)} />
      </div>

      <div className="workspace-grid-two">
        <section className="glass-panel">
          <div className="panel-top">
            <div>
              <h3>Kehadiran 7 Hari Terakhir</h3>
              <p>Jumlah pegawai per status, dihitung dari data presensi</p>
            </div>
            <div className="legend-dots">
              <span><i style={{ background: "#2563eb" }} />Hadir</span>
              <span><i style={{ background: "#f59e0b" }} />Terlambat</span>
              <span><i style={{ background: "#ef4444" }} />Tidak hadir</span>
            </div>
          </div>
          <div className="chart-canvas">
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={weekly} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
                <defs>
                  <linearGradient id="blueGrad" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stopColor="#2563eb" stopOpacity={0.3} />
                    <stop offset="100%" stopColor="#2563eb" stopOpacity={0} />
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="var(--border-color)" />
                <XAxis dataKey="day" axisLine={false} tickLine={false} tick={axisTick} />
                <YAxis allowDecimals={false} axisLine={false} tickLine={false} tick={axisTick} />
                <Tooltip contentStyle={tooltipStyle} />
                <Area type="monotone" name="Hadir" dataKey="hadir" stroke="#2563eb" strokeWidth={3} fill="url(#blueGrad)" />
                <Area type="monotone" name="Terlambat" dataKey="terlambat" stroke="#f59e0b" strokeWidth={2} fill="transparent" />
                <Area type="monotone" name="Tidak hadir" dataKey="tidak" stroke="#ef4444" strokeWidth={2} fill="transparent" />
              </AreaChart>
            </ResponsiveContainer>
          </div>
        </section>

        <section className="glass-panel">
          <div className="panel-top">
            <div>
              <h3>Status Kehadiran Hari Ini</h3>
              <p>Persentase dari {totalEmp} pegawai</p>
            </div>
          </div>
          <div className="donut-box">
            <ResponsiveContainer width="100%" height="100%">
              <PieChart>
                <Pie
                  data={donutHasData ? donut.filter((d) => d.value > 0) : [{ name: "Belum ada data", value: 1, color: "#e2e8f0" }]}
                  dataKey="value" nameKey="name" innerRadius={55} outerRadius={80} paddingAngle={4} stroke="none"
                >
                  {(donutHasData ? donut.filter((d) => d.value > 0) : [{ name: "kosong", color: "#e2e8f0" }]).map((d) => (
                    <Cell key={d.name} fill={d.color} />
                  ))}
                </Pie>
                <Tooltip contentStyle={tooltipStyle} />
              </PieChart>
            </ResponsiveContainer>
            <div className="donut-center-info">
              <strong>{pct(presentToday)}%</strong>
              <small>hadir</small>
            </div>
          </div>
          <div className="dist-list">
            {donut.map((d) => (
              <div className="dist-row" key={d.name}>
                <span><i style={{ background: d.color }} />{d.name}</span>
                <strong>{d.value} <em className="dist-pct">{pct(d.value)}%</em></strong>
              </div>
            ))}
          </div>
        </section>
      </div>

      <section className="glass-panel">
        <div className="panel-top">
          <div>
            <h3>Pegawai yang Sedang Bertugas</h3>
            <p>{dutyNow} bertugas sekarang, {onDuty.length - dutyNow} sudah selesai hari ini</p>
          </div>
        </div>
        <div className="custom-table-container">
          <table className="custom-data-table">
            <thead>
              <tr><th>PEGAWAI</th><th>JABATAN</th><th>PRESENSI MASUK</th><th>PRESENSI</th><th>STATUS</th></tr>
            </thead>
            <tbody>
              {onDuty.map((r, i) => (
                <tr key={r.id ?? i}>
                  <td><Person name={r.name} sub={r.department} index={i} /></td>
                  <td>{r.position}</td>
                  <td><span className="time-chip"><Clock3 size={13} />{r.checkIn || "—"}</span></td>
                  <td><StatusPill status={r.status} /></td>
                  <td><StatusPill status={r.duty} /></td>
                </tr>
              ))}
            </tbody>
          </table>
          {!onDuty.length && <EmptyBox text="Belum ada pegawai yang presensi masuk hari ini." />}
        </div>
      </section>
    </>
  );

  const filterBar = (
    <div className="filter-bar">
      <select className="form-control" value={deptFilter} onChange={(e) => setDeptFilter(e.target.value)} aria-label="Departemen">
        <option value="Semua">Semua departemen</option>
        {departments.map((d) => <option key={d} value={d}>{d}</option>)}
      </select>
      <div className="workspace-search">
        <Search size={15} />
        <input value={nameQuery} onChange={(e) => setNameQuery(e.target.value)} placeholder="Cari nama pegawai…" />
      </div>
    </div>
  );

  const renderPegawai = () => (
    <>
      <PageHeading title="Manajemen Pegawai" sub="Kelola data, jadwal, presensi, dan pengajuan cuti">
        {tab === "pegawai" && (
          <>
            <button className="btn-secondary-white" onClick={exportEmployees}><Download size={15} /> Export CSV</button>
            <button className="btn-main-blue" onClick={() => setModal({ type: "employee" })}><Plus size={15} /> Tambah pegawai</button>
          </>
        )}
        {tab === "jadwal" && (
          <button className="btn-main-blue" onClick={() => setModal({ type: "schedule" })}><Plus size={15} /> Tambah jadwal</button>
        )}
        {tab === "riwayat" && (
          <>
            <button className="btn-secondary-white" onClick={exportHistory}><Download size={15} /> Export CSV</button>
            <button className="btn-main-blue" onClick={() => setModal({ type: "attendance" })}><Plus size={15} /> Tambah presensi</button>
          </>
        )}
        {tab === "cuti" && (
          <button className="btn-main-blue" onClick={() => setModal({ type: "leave" })}><Plus size={15} /> Tambah pengajuan</button>
        )}
      </PageHeading>

      <div className="stats-grid-5">
        <StatCard tone="blue" icon={Users} label="Total Pegawai" value={totalEmp} hint={`${departments.length} departemen`} />
        <StatCard tone="green" icon={UserCheck} label="Bertugas Sekarang" value={dutyNow} hint={`${presentToday} presensi hari ini`} />
        <StatCard tone="orange" icon={FileText} label="Cuti Menunggu" value={pendingLeaves} hint="Perlu keputusan admin" />
        <StatCard tone="slate" icon={CalendarDays} label="Jadwal Terdaftar" value={schedules.length} hint="Reguler dan shift" />
      </div>

      <section className="glass-panel">
        <Tabs
          value={tab}
          onChange={setTab}
          items={[
            { id: "pegawai", label: "Data Pegawai", icon: Users, count: employees.length },
            { id: "jadwal", label: "Jadwal & Shift", icon: CalendarDays, count: schedules.length },
            { id: "riwayat", label: "Riwayat Presensi", icon: History },
            { id: "cuti", label: "Pengajuan Cuti", icon: FileText, count: pendingLeaves },
          ]}
        />

        {/* ---------- Data pegawai ---------- */}
        {tab === "pegawai" && (
          <>
            {filterBar}
            <div className="custom-table-container">
              <table className="custom-data-table">
                <thead>
                  <tr><th>PEGAWAI</th><th>JABATAN</th><th>DEPARTEMEN</th><th>KONTAK</th><th>HARI INI</th><th>AKSI</th></tr>
                </thead>
                <tbody>
                  {filteredEmployees.map((e, i) => (
                    <tr key={e.id ?? i}>
                      <td><Person name={e.name} sub={e.employeeCode || "Belum ada nomor induk"} index={i} /></td>
                      <td>{e.position}</td>
                      <td><span className="dept-tag"><Building2 size={12} />{e.department}</span></td>
                      <td>
                        <div className="cell-stack"><span>{e.email || "—"}</span><small>{e.phone || "—"}</small></div>
                      </td>
                      <td><StatusPill status={stateOf(e)} /></td>
                      <td>
                        <RowActions
                          onEdit={() => setModal({ type: "employee", item: e })}
                          onDelete={() => askDelete("employees", e, "pegawai", `Data ${e.name} akan dihapus dari sistem.`)}
                        >
                          <button
                            className="icon-btn-sm"
                            title="Lihat riwayat presensi"
                            onClick={() => { setHistoryEmployee(String(e.id)); setTab("riwayat"); }}
                          >
                            <History size={15} />
                          </button>
                        </RowActions>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!filteredEmployees.length && <EmptyBox text="Tidak ada pegawai yang cocok. Ubah filter atau tambah pegawai baru." />}
            </div>
          </>
        )}

        {/* ---------- Jadwal & shift ---------- */}
        {tab === "jadwal" && (
          <>
            <div className="mini-card-grid">
              {[
                { id: "Semua", title: "Semua jadwal", sub: "Reguler dan shift", count: scheduleBase.length },
                { id: "Reguler", title: "Reguler", sub: `${REGULAR_HOURS[0]} – ${REGULAR_HOURS[1]}`, count: scheduleCount("Reguler") },
                ...Object.entries(SHIFTS).map(([name, [a, b]]) => ({
                  id: name, title: `Shift ${name}`, sub: `${a} – ${b}`, count: scheduleCount(name),
                })),
              ].map((c) => (
                <button key={c.id} className={`mini-card ${scheduleKind === c.id ? "active" : ""}`} onClick={() => setScheduleKind(c.id)}>
                  <strong>{c.count}</strong>
                  <span>{c.title}</span>
                  <small>{c.sub}</small>
                </button>
              ))}
            </div>
            {filterBar}
            <div className="custom-table-container">
              <table className="custom-data-table">
                <thead>
                  <tr><th>PEGAWAI</th><th>DEPARTEMEN</th><th>TIPE</th><th>JAM KERJA</th><th>HARI / TANGGAL</th><th>AKSI</th></tr>
                </thead>
                <tbody>
                  {filteredSchedules.map((s, i) => {
                    const e = empMap.get(String(s.employeeId));
                    return (
                      <tr key={s.id ?? i}>
                        <td><Person name={nameOf(s.employeeId, s.name)} sub={e?.position} index={i} /></td>
                        <td>{e?.department || "—"}</td>
                        <td>
                          <div className="cell-stack">
                            <span><StatusPill status={s.kind} /></span>
                            <small>{s.kind === "Shift" ? `Shift ${s.shift}` : "Jam kantor"}</small>
                          </div>
                        </td>
                        <td><span className="time-chip"><Clock3 size={13} />{s.start} – {s.end}</span></td>
                        <td>
                          {s.kind === "Shift" ? fmtDate(s.date) : (
                            <div className="day-dots">
                              {DAYS.map((d) => <span key={d} className={s.days.includes(d) ? "on" : ""}>{d}</span>)}
                            </div>
                          )}
                          {s.note && <small className="muted-note">{s.note}</small>}
                        </td>
                        <td>
                          <RowActions
                            onEdit={() => setModal({ type: "schedule", item: s })}
                            onDelete={() => askDelete("schedules", s, "jadwal", `Jadwal ${nameOf(s.employeeId, s.name)} akan dihapus.`)}
                          />
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
              {!filteredSchedules.length && <EmptyBox text="Belum ada jadwal. Pilih “Tambah jadwal” untuk membuat jadwal reguler atau shift." />}
            </div>
          </>
        )}

        {/* ---------- Riwayat presensi ---------- */}
        {tab === "riwayat" && (
          <>
            <div className="filter-bar">
              <select className="form-control" value={deptFilter} onChange={(e) => setDeptFilter(e.target.value)} aria-label="Departemen">
                <option value="Semua">Semua departemen</option>
                {departments.map((d) => <option key={d} value={d}>{d}</option>)}
              </select>
              <select className="form-control" value={historyEmployee} onChange={(e) => setHistoryEmployee(e.target.value)} aria-label="Pegawai">
                <option value="">Semua pegawai</option>
                {employees.map((e) => <option key={e.id} value={String(e.id)}>{e.name}</option>)}
              </select>
              <div className="workspace-search">
                <Search size={15} />
                <input value={nameQuery} onChange={(e) => setNameQuery(e.target.value)} placeholder="Cari nama pegawai…" />
              </div>
            </div>
            <div className="filter-bar">
              <label className="date-field">Dari
                <input type="date" className="form-control" value={historyFrom} max={historyTo || undefined} onChange={(e) => setHistoryFrom(e.target.value)} />
              </label>
              <label className="date-field">Sampai
                <input type="date" className="form-control" value={historyTo} min={historyFrom || undefined} onChange={(e) => setHistoryTo(e.target.value)} />
              </label>
              <Chips
                value=""
                onChange={(id) => {
                  const ranges = {
                    today: [todayStr, todayStr],
                    week: [localISO(addDays(new Date(), -6)), todayStr],
                    month: [`${todayStr.slice(0, 8)}01`, todayStr],
                    all: ["", ""],
                  };
                  setHistoryFrom(ranges[id][0]);
                  setHistoryTo(ranges[id][1]);
                }}
                items={[
                  { id: "today", label: "Hari ini" },
                  { id: "week", label: "7 hari" },
                  { id: "month", label: "Bulan ini" },
                  { id: "all", label: "Semua tanggal" },
                ]}
              />
            </div>

            <div className="summary-strip">
              <span>{historyRows.length} catatan</span>
              {STATUSES.map((s) => (
                <span key={s} className={`pill-status ${PILL[s]}`}>{s} {historyTally[s]}</span>
              ))}
            </div>

            <div className="custom-table-container">
              <table className="custom-data-table">
                <thead>
                  <tr><th>TANGGAL</th><th>PEGAWAI</th><th>JAM MASUK</th><th>JAM KELUAR</th><th>DURASI</th><th>STATUS</th><th>AKSI</th></tr>
                </thead>
                <tbody>
                  {historyRows.map((a, i) => (
                    <tr key={a.id ?? i}>
                      <td>{fmtDate(a.date)}</td>
                      <td><Person name={nameOf(a.employeeId, a.name)} sub={empMap.get(String(a.employeeId))?.position} index={i} /></td>
                      <td>{a.checkIn || "—"}</td>
                      <td>{a.checkOut || "—"}</td>
                      <td>{workDuration(a.checkIn, a.checkOut)}</td>
                      <td><StatusPill status={a.status} /></td>
                      <td>
                        <RowActions
                          onEdit={() => setModal({ type: "attendance", item: a })}
                          onDelete={() => askDelete("attendances", a, "presensi", `Presensi ${nameOf(a.employeeId, a.name)} pada ${fmtDate(a.date)} akan dihapus.`)}
                        />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!historyRows.length && <EmptyBox text="Tidak ada presensi pada rentang tanggal ini. Coba perluas tanggal atau pilih “Semua tanggal”." />}
            </div>
          </>
        )}

        {/* ---------- Pengajuan cuti ---------- */}
        {tab === "cuti" && (
          <>
            <div className="filter-bar">
              <select className="form-control" value={deptFilter} onChange={(e) => setDeptFilter(e.target.value)} aria-label="Departemen">
                <option value="Semua">Semua departemen</option>
                {departments.map((d) => <option key={d} value={d}>{d}</option>)}
              </select>
              <div className="workspace-search">
                <Search size={15} />
                <input value={nameQuery} onChange={(e) => setNameQuery(e.target.value)} placeholder="Cari nama pegawai…" />
              </div>
              <Chips
                value={leaveFilter}
                onChange={setLeaveFilter}
                items={["Semua", "Menunggu", "Disetujui", "Ditolak"].map((s) => ({
                  id: s, label: s, count: s === "Semua" ? leaveBase.length : leaveBase.filter((l) => l.status === s).length,
                }))}
              />
            </div>
            <div className="custom-table-container">
              <table className="custom-data-table">
                <thead>
                  <tr><th>PEGAWAI</th><th>JENIS</th><th>PERIODE</th><th>ALASAN</th><th>STATUS</th><th>AKSI</th></tr>
                </thead>
                <tbody>
                  {filteredLeaves.map((l, i) => {
                    const dur = daysBetween(l.startDate, l.endDate);
                    return (
                      <tr key={l.id ?? i}>
                        <td><Person name={nameOf(l.employeeId, l.name)} sub={empMap.get(String(l.employeeId))?.position} index={i} /></td>
                        <td>{l.type}</td>
                        <td>
                          <div className="cell-stack">
                            <span>{fmtDate(l.startDate)} – {fmtDate(l.endDate)}</span>
                            <small>{dur ? `${dur} hari` : "—"}</small>
                          </div>
                        </td>
                        <td className="reason-cell">{l.reason || "—"}</td>
                        <td><StatusPill status={l.status} /></td>
                        <td>
                          <RowActions
                            onEdit={() => setModal({ type: "leave", item: l })}
                            onDelete={() => askDelete("leaves", l, "pengajuan cuti", `Pengajuan ${l.type} milik ${nameOf(l.employeeId, l.name)} akan dihapus.`)}
                          >
                            {l.status === "Menunggu" && (
                              <>
                                <button className="icon-btn-sm ok" title="Setujui" onClick={() => setLeaveStatus(l, "Disetujui")}><Check size={15} /></button>
                                <button className="icon-btn-sm danger" title="Tolak" onClick={() => setLeaveStatus(l, "Ditolak")}><X size={15} /></button>
                              </>
                            )}
                          </RowActions>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
              {!filteredLeaves.length && <EmptyBox text="Belum ada pengajuan cuti pada filter ini." />}
            </div>
          </>
        )}
      </section>
    </>
  );

  const renderLaporan = () => (
    <>
      <PageHeading title="Laporan Kehadiran" sub={`Rekap ${fmtMonth(reportMonth)} · ${report.scope.length} pegawai · ${report.workdays} hari kerja berjalan`}>
        <button className="btn-main-blue" onClick={exportReport}><Download size={15} /> Export CSV</button>
      </PageHeading>

      <section className="glass-panel">
        <div className="filter-bar">
          <div className="month-nav">
            <button className="icon-action-btn" onClick={() => setReportMonth(shiftMonth(reportMonth, -1))} aria-label="Bulan sebelumnya">
              <ChevronRight size={16} className="rotate-180" />
            </button>
            <input type="month" className="form-control" value={reportMonth} onChange={(e) => e.target.value && setReportMonth(e.target.value)} aria-label="Pilih bulan" />
            <button className="icon-action-btn" onClick={() => setReportMonth(shiftMonth(reportMonth, 1))} aria-label="Bulan berikutnya">
              <ChevronRight size={16} />
            </button>
          </div>
          <select className="form-control" value={reportDept} onChange={(e) => setReportDept(e.target.value)} aria-label="Departemen">
            <option value="Semua">Semua departemen</option>
            {departments.map((d) => <option key={d} value={d}>{d}</option>)}
          </select>
          <div className="workspace-search">
            <Search size={15} />
            <input value={reportQuery} onChange={(e) => setReportQuery(e.target.value)} placeholder="Cari nama pegawai…" />
          </div>
        </div>
      </section>

      <div className="stats-grid-5">
        <StatCard tone="blue" icon={Users} label="Total Pegawai" value={report.scope.length} hint={`Tingkat kehadiran ${report.rate}%`} />
        <StatCard tone="green" icon={UserCheck} label="Hadir" value={report.totals.Hadir} hint="hari kerja, tepat waktu" />
        <StatCard tone="orange" icon={AlertCircle} label="Terlambat" value={report.totals.Terlambat} hint={`${report.late.reduce((s, r) => s + r.minutes, 0)} menit total`} />
        <StatCard tone="cyan" icon={FileText} label="Izin / Sakit" value={report.totals.Izin} hint="selama bulan ini" />
        <StatCard tone="red" icon={UserX} label="Tidak Hadir" value={report.totals["Tidak Hadir"]} hint="tanpa keterangan" />
      </div>

      <section className="glass-panel">
        <div className="panel-top">
          <div>
            <h3>Grafik Kehadiran Harian</h3>
            <p>{fmtMonth(reportMonth)}</p>
          </div>
          <div className="legend-dots">
            <span><i style={{ background: "#2563eb" }} />Hadir</span>
            <span><i style={{ background: "#f59e0b" }} />Terlambat</span>
            <span><i style={{ background: "#06b6d4" }} />Izin</span>
            <span><i style={{ background: "#ef4444" }} />Tidak hadir</span>
          </div>
        </div>
        <div className="chart-canvas">
          {report.daily.length ? (
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={report.daily} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="var(--border-color)" />
                <XAxis dataKey="day" axisLine={false} tickLine={false} tick={axisTick} />
                <YAxis allowDecimals={false} axisLine={false} tickLine={false} tick={axisTick} />
                <Tooltip contentStyle={tooltipStyle} cursor={{ fill: "var(--blue-soft)" }} labelFormatter={(d) => `Tanggal ${d}`} />
                <Bar name="Hadir" dataKey="hadir" stackId="a" fill="#2563eb" />
                <Bar name="Terlambat" dataKey="terlambat" stackId="a" fill="#f59e0b" />
                <Bar name="Izin" dataKey="izin" stackId="a" fill="#06b6d4" />
                <Bar name="Tidak hadir" dataKey="tidak" stackId="a" fill="#ef4444" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          ) : (
            <EmptyBox text="Bulan ini belum berjalan, belum ada data untuk ditampilkan." />
          )}
        </div>
      </section>

      <section className="glass-panel">
        <Tabs
          value={reportView}
          onChange={setReportView}
          items={[
            { id: "harian", label: "Rekap Harian", icon: CalendarDays },
            { id: "bulanan", label: "Rekap Bulanan per Pegawai", icon: Users },
            { id: "terlambat", label: "Keterlambatan", icon: Clock3, count: report.late.length },
          ]}
        />

        {reportView === "harian" && (
          <div className="custom-table-container">
            <table className="custom-data-table">
              <thead>
                <tr><th>TANGGAL</th><th>HADIR</th><th>TERLAMBAT</th><th>IZIN</th><th>TIDAK HADIR</th><th>TERCATAT</th><th>KEHADIRAN</th></tr>
              </thead>
              <tbody>
                {[...report.daily].reverse().map((d) => (
                  <tr key={d.iso} className={d.weekend ? "row-weekend" : ""}>
                    <td><strong>{d.label}</strong></td>
                    <td>{d.hadir}</td><td>{d.terlambat}</td><td>{d.izin}</td><td>{d.tidak}</td><td>{d.total}</td>
                    <td><div className="mini-bar"><i style={{ width: `${d.rate}%` }} /><span>{d.rate}%</span></div></td>
                  </tr>
                ))}
              </tbody>
              {report.daily.length > 0 && (
                <tfoot>
                  <tr>
                    <td>Total bulan ini</td>
                    <td>{report.totals.Hadir}</td><td>{report.totals.Terlambat}</td><td>{report.totals.Izin}</td>
                    <td>{report.totals["Tidak Hadir"]}</td>
                    <td>{report.totals.Hadir + report.totals.Terlambat + report.totals.Izin + report.totals["Tidak Hadir"]}</td>
                    <td>{report.rate}%</td>
                  </tr>
                </tfoot>
              )}
            </table>
            {!report.daily.length && <EmptyBox text="Belum ada hari yang berjalan pada bulan ini." />}
          </div>
        )}

        {reportView === "bulanan" && (
          <div className="custom-table-container">
            <table className="custom-data-table">
              <thead>
                <tr><th>PEGAWAI</th><th>HADIR</th><th>TERLAMBAT</th><th>IZIN</th><th>TIDAK HADIR</th><th>TOTAL TELAT</th><th>KEHADIRAN</th></tr>
              </thead>
              <tbody>
                {report.monthly.map((r, i) => (
                  <tr key={r.id ?? i}>
                    <td><Person name={r.name} sub={`${r.position} · ${r.department}`} index={i} /></td>
                    <td>{r.hadir}</td><td>{r.terlambat}</td><td>{r.izin}</td><td>{r.tidak}</td>
                    <td>{r.lateMin ? fmtMinutes(r.lateMin) : "—"}</td>
                    <td><div className="mini-bar"><i style={{ width: `${r.rate}%` }} /><span>{r.rate}%</span></div></td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!report.monthly.length && <EmptyBox text="Tidak ada pegawai yang cocok dengan filter." />}
          </div>
        )}

        {reportView === "terlambat" && (
          <div className="custom-table-container">
            <table className="custom-data-table">
              <thead>
                <tr><th>TANGGAL</th><th>PEGAWAI</th><th>JAM MASUK</th><th>TERLAMBAT</th></tr>
              </thead>
              <tbody>
                {report.late.map((r, i) => (
                  <tr key={r.id ?? i}>
                    <td>{fmtDate(r.date)}</td>
                    <td><Person name={r.name} sub={r.position} index={i} /></td>
                    <td>{r.checkIn || "—"}</td>
                    <td><span className="pill-status st-terlambat">{fmtMinutes(r.minutes)}</span></td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!report.late.length && <EmptyBox text="Tidak ada keterlambatan pada bulan ini." />}
          </div>
        )}
      </section>
    </>
  );

  const loginAt = sessionStorage.getItem(LOGIN_AT_KEY);
  const adminName = user?.name || "Administrator";

  const renderKeluar = () => (
    <>
      <section className="glass-panel profile-card">
        <div className="profile-banner" />
        <div className="profile-main">
          <div className="profile-avatar-lg">{adminName.charAt(0).toUpperCase()}</div>
          <div className="profile-id">
            <h1>{adminName}</h1>
            <p>{user?.email || "admin@aptiva.com"}</p>
          </div>
          <span className="pill-status st-bertugas"><ShieldCheck size={12} /> Super Administrator</span>
        </div>
        <div className="session-grid">
          <div><small>Sesi aktif sejak</small><strong>{loginAt ? new Date(loginAt).toLocaleString("id-ID", { dateStyle: "medium", timeStyle: "short" }) : "—"}</strong></div>
          <div><small>Pegawai dikelola</small><strong>{totalEmp} orang</strong></div>
          <div><small>Cuti menunggu</small><strong>{pendingLeaves} pengajuan</strong></div>
        </div>
      </section>

      <div className="workspace-grid-two">
        <section className="glass-panel">
          <div className="panel-top">
            <div>
              <h3>Hak akses administrator</h3>
              <p>Admin memiliki akses penuh ke seluruh data sistem</p>
            </div>
          </div>
          <div className="perm-grid">
            {[
              { icon: Users, t: "Data pegawai", d: "Tambah, ubah, dan hapus" },
              { icon: CalendarDays, t: "Jadwal & shift", d: "Atur reguler dan shift" },
              { icon: History, t: "Presensi", d: "Koreksi dan input manual" },
              { icon: FileText, t: "Pengajuan cuti", d: "Setujui, tolak, ubah, hapus" },
              { icon: Download, t: "Laporan", d: "Rekap bulanan dan CSV" },
              { icon: KeyRound, t: "Akses penuh", d: "Seluruh menu administrasi" },
            ].map(({ icon: Icon, t, d }) => (
              <div className="perm-item" key={t}>
                <span><Icon size={18} /></span>
                <div><strong>{t}</strong><small>{d}</small></div>
              </div>
            ))}
          </div>
        </section>

        <section className="glass-panel logout-panel">
          <div className="panel-top">
            <div>
              <h3>Keluar dari akun</h3>
              <p>Yang terjadi saat Anda keluar</p>
            </div>
          </div>
          <ol className="logout-steps">
            <li>Sesi administrator dicabut dari server.</li>
            <li>Token akses dihapus dari browser ini.</li>
            <li>
              {offlineKeys.length
                ? `Data ${offlineKeys.join(", ")} yang belum tersambung ke server tetap tersimpan di browser ini.`
                : "Seluruh perubahan sudah tersimpan di server."}
            </li>
            <li>Untuk masuk kembali, gunakan email dan kata sandi administrator.</li>
          </ol>
          <button
            className="btn-logout-big"
            onClick={() => setModal({
              type: "confirm",
              title: "Keluar dari akun?",
              message: "Anda akan diarahkan ke halaman masuk dan perlu login ulang untuk membuka dashboard.",
              confirmLabel: "Ya, keluar",
              onConfirm: handleLogout,
            })}
          >
            <LogOut size={18} /> Keluar dari akun
          </button>
        </section>
      </div>
    </>
  );

  const navItems = [
    { id: "dashboard", label: "Dashboard", icon: LayoutDashboard },
    { id: "pegawai", label: "Pegawai", icon: Users, badge: pendingLeaves },
    { id: "laporan", label: "Laporan", icon: FileText },
    { id: "pengumuman", label: "Pengumuman", icon: Bell },
  ];
  const pageLabel = [...navItems, { id: "keluar", label: "Keluar" }].find((n) => n.id === page)?.label;

  const goTo = (id) => {
    setPage(id);
    setMobileMenu(false);
  };

  return (
    <div className={`app-floating-layout ${sidebarOpen ? "" : "is-compact"} ${mobileMenu ? "has-mobile-menu" : ""}`}>
      {mobileMenu && <div className="mobile-backdrop" onClick={() => setMobileMenu(false)} />}

      <aside className="floating-sidebar">
        <div className="sidebar-brand">
          <div className="brand-logo-pill"><ShieldCheck size={20} /></div>
          {sidebarOpen && <div className="brand-title">APTIVA<span>ADMIN SYSTEM</span></div>}
        </div>

        <nav className="floating-nav-menu">
          {navItems.map(({ id, label, icon: Icon, badge }) => (
            <button
              key={id}
              className={`nav-btn-item ${page === id ? "active" : ""}`}
              onClick={() => goTo(id)}
              title={!sidebarOpen ? label : ""}
            >
              <Icon size={20} />
              {sidebarOpen && <span>{label}</span>}
              {sidebarOpen && badge > 0 && <span className="nav-tag-count">{badge}</span>}
            </button>
          ))}
        </nav>

        <button
          className={`nav-btn-item nav-logout ${page === "keluar" ? "active" : ""}`}
          onClick={() => goTo("keluar")}
          title={!sidebarOpen ? "Keluar" : ""}
        >
          <LogOut size={20} />
          {sidebarOpen && <span>Keluar</span>}
        </button>

        <div className="sidebar-bottom-profile" onClick={() => goTo("keluar")}>
          <div className="avatar-circle-sm">{adminName.charAt(0).toUpperCase()}</div>
          {sidebarOpen && (
            <div className="user-text-meta">
              <strong>{adminName}</strong>
              <small>{user?.email || "admin@aptiva.com"}</small>
            </div>
          )}
        </div>
      </aside>

      <main className="main-workspace">
        <header className="workspace-header">
          <div className="header-title-box">
            <button className="btn-mobile-toggle" onClick={() => setMobileMenu(!mobileMenu)} aria-label="Menu"><Menu size={20} /></button>
            <button className="btn-collapse-sidebar" onClick={() => setSidebarOpen(!sidebarOpen)} aria-label="Ciutkan sidebar">
              <ChevronRight size={18} className={sidebarOpen ? "rotate-180" : ""} />
            </button>
            <div className="header-breadcrumbs">
              <span>Portal</span>
              <ChevronRight size={14} />
              <strong>{pageLabel}</strong>
            </div>
          </div>

          <div className="header-actions-box">
            <button className="icon-action-btn" onClick={() => setDarkMode(!darkMode)} title="Ganti tema">
              {darkMode ? <Sun size={18} /> : <Moon size={18} />}
            </button>
            <button
              className={`icon-action-btn ${pendingLeaves ? "notif" : ""}`}
              title={pendingLeaves ? `${pendingLeaves} pengajuan cuti menunggu` : "Tidak ada notifikasi"}
              onClick={() => { setPage("pegawai"); setTab("cuti"); setLeaveFilter("Menunggu"); }}
            >
              <Bell size={18} />
              {pendingLeaves > 0 && <span className="dot"></span>}
            </button>
          </div>
        </header>

        <div className="workspace-scroll-body">
          {loadError && (
            <div className="banner-alert-warning">
              <AlertCircle size={18} />
              <span>{loadError}</span>
              <button className="icon-action-btn" onClick={() => loadData(token)} aria-label="Coba lagi"><RefreshCw size={14} /></button>
            </div>
          )}
          {offlineKeys.length > 0 && (
            <div className="banner-info">
              <AlertCircle size={18} />
              <span>
                Endpoint {offlineKeys.map((k) => ENDPOINTS[k]).join(", ")} belum tersedia di server.
                Perubahan pada data ini disimpan sementara di browser.
              </span>
            </div>
          )}

          {page === "dashboard" && renderDashboard()}
          {page === "pegawai" && renderPegawai()}
          {page === "laporan" && renderLaporan()}
          {page === "pengumuman" && <Announcements apiFetch={apiFetch} employees={employees} notify={notify} />}
          {page === "keluar" && renderKeluar()}
        </div>
      </main>

      {renderModal()}

      {toast && (
        <div className={`toast ${toast.type}`} role="status">
          {toast.type === "error" ? <AlertCircle size={16} /> : <CheckCircle2 size={16} />}
          {toast.text}
        </div>
      )}
    </div>
  );
}