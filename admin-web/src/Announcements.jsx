import { useCallback, useEffect, useState } from "react";

const EMPTY = { title: "", message: "", employee_id: "" };

export default function Announcements({ apiFetch, employees, notify }) {
  const [list, setList] = useState([]);
  const [form, setForm] = useState(EMPTY);
  const [busy, setBusy] = useState(false);

  const load = useCallback(
    () => apiFetch("/announcements").then((r) => setList(r.data || [])),
    [apiFetch],
  );

  useEffect(() => {
    load().catch((e) => notify(e.message, "error"));
    // cukup dimuat sekali saat halaman dibuka
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [load]);

  const set = (key) => (e) => setForm({ ...form, [key]: e.target.value });

  async function send(event) {
    event.preventDefault();
    setBusy(true);
    try {
      await apiFetch("/announcements", {
        method: "POST",
        body: JSON.stringify({ ...form, employee_id: form.employee_id || null }),
      });
      setForm(EMPTY);
      await load();
      notify("Pengumuman terkirim.");
    } catch (e) {
      notify(e.message, "error");
    }
    setBusy(false);
  }

  async function remove(id) {
    if (!window.confirm("Hapus pengumuman ini?")) return;
    try {
      await apiFetch(`/announcements/${id}`, { method: "DELETE" });
      await load();
    } catch (e) {
      notify(e.message, "error");
    }
  }

  return (
    <>
      <section className="glass-panel" style={{ padding: 24 }}>
        <h3>Kirim pengumuman</h3>
        <form onSubmit={send}>
          <div className="form-grid">
            <div className="field-group">
              <label>Judul</label>
              <input className="form-control" required maxLength={150} value={form.title} onChange={set("title")} />
            </div>
            <div className="field-group">
              <label>Tujuan</label>
              <select className="form-control" value={form.employee_id} onChange={set("employee_id")}>
                <option value="">Semua pegawai</option>
                {employees.map((e) => <option key={e.id} value={e.id}>{e.name}</option>)}
              </select>
            </div>
            <div className="field-group wide">
              <label>Isi pesan</label>
              <textarea className="form-control" rows={3} required value={form.message} onChange={set("message")} />
            </div>
          </div>
          <button type="submit" className="btn-main-blue" disabled={busy} style={{ marginTop: 12 }}>
            {busy ? "Mengirim..." : "Kirim"}
          </button>
        </form>
      </section>

      <section className="glass-panel" style={{ padding: 24, marginTop: 16 }}>
        <h3>Sudah dikirim</h3>
        {list.length === 0 && <p>Belum ada pengumuman.</p>}
        {list.map((a) => (
          <div key={a.id} style={{ display: "flex", justifyContent: "space-between", gap: 12, padding: "12px 0" }}>
            <div>
              <strong>{a.title}</strong>
              <p style={{ whiteSpace: "pre-wrap" }}>{a.message}</p>
              <small>Untuk: {a.employee ? a.employee.name : "Semua pegawai"}</small>
            </div>
            <button type="button" className="btn-secondary-white" onClick={() => remove(a.id)}>Hapus</button>
          </div>
        ))}
      </section>
    </>
  );
}
