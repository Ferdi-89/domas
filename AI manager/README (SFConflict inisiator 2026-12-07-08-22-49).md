# 🤖 AI MANAGER — SISTEM INISIATOR
## Pusat Komando, Panduan Arsitektur, dan Pembagian Kerja Multi-AI
**Proyek:** INISIATOR (Sistem Pengelolaan Keuangan Mahasiswa Berbasis Mobile & Web Adaptive)  
**Institusi:** Politeknik Negeri Padang — Jurusan Teknologi Informasi — D4 TRPL 3A  
**Versi Repositori:** 1.0.0  
**Tanggal Update Terakhir:** November 2026  

---

## 📌 1. TUJUAN FOLDER INI
Folder `AI manager/` dirancang khusus sebagai **Single Source of Truth (SSOT)** dan **Living Knowledge Base** untuk agen kecerdasan buatan (AI / LLM) maupun tim pengembang manusia.

Tujuan utama folder ini:
1. **Zero-Context-Loss**: Setiap AI yang baru masuk ke repositori ini dapat langsung memahami seluruh konteks proyek tanpa perlu membaca ulang seluruh file mentah dari awal.
2. **Keterlacakan Status Proyek (Sudah vs Belum)**: Mengetahui secara presisi apa saja artefak yang telah selesai 100% (dokumen, diagram, DDL) dan apa yang masih **0% / belum dibangun** (implementasi source code backend, frontend, database, pengujian).
3. **Pembagian Kerja Terstruktur (AI Specialization)**: Membagi tugas implementasi secara modular kepada peran AI spesifik (Backend Engineer AI, Flutter Engineer AI, Database & DevOps AI, QA & Testing AI).
4. **Standardisasi Mutu & SOP**: Memastikan setiap kode yang dihasilkan mematuhi kaidah arsitektur bersih (*Clean Architecture*), standar keamanan data, dan spesifikasi 35 Use Cases.

---

## 🗂️ 2. STRUKTUR DAN DIREKTORI DOKUMEN AI MANAGER

| Berkas | Judul & Deskripsi | Target Pembaca AI |
| :--- | :--- | :--- |
| [README.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/README.md) | **Pusat Komando & Navigasi**: Ringkasan folder, aturan utama, dan cara kerja. | Seluruh AI / Pengembang |
| [01_PROJECT_OVERVIEW.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/01_PROJECT_OVERVIEW.md) | **Analisis Sistem Menyeluruh**: Latar belakang, SDGs, 35 Use Cases, arsitektur sistem, domain entity, dan skema data. | Analis, Lead Architect, Semua AI |
| [02_PROJECT_STATUS_MATRIX.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/02_PROJECT_STATUS_MATRIX.md) | **Matriks Status Pembangunan**: Audit komprehensif apa yang sudah selesai vs apa yang belum dibangun sama sekali. | AI Project Manager, Semua AI |
| [03_AI_WORK_BREAKDOWN.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/03_AI_WORK_BREAKDOWN.md) | **Pembagian Kerja AI (WBS)**: Definisi 5 peran AI, alokasi modul, dependensi tugas, dan matriks tanggung jawab (RACI). | AI Pelaksana Task |
| [04_DEVELOPMENT_ROADMAP.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/04_DEVELOPMENT_ROADMAP.md) | **Roadmap Eksekusi Bertahap (Sprint 1 - 6)**: Milestone mingguan, deliverable spesifik, acceptance criteria, dan DoD. | AI Developer, Reviewer |
| [05_INSTRUCTIONS_AND_SOP.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/05_INSTRUCTIONS_AND_SOP.md) | **Instruksi Kerja & SOP Baku**: Aturan clean code, struktur folder proyek, skema API JSON, konvensi penamaan, dan keamanan data. | Backend Dev AI, Flutter Dev AI |
| [06_QUICKSTART_FOR_NEXT_AI.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/06_QUICKSTART_FOR_NEXT_AI.md) | **Protokol Hand-over & Prompt Siap Pakai**: Panduan langkah awal untuk AI berikutnya agar langsung mulai bekerja tanpa bingung. | AI yang Baru Masuk |

---

## ⚡ 3. EXECUTIVE SUMMARY (KONDISI PROYEK SAAT INI)

> [!IMPORTANT]
> **STATUS FASE PROYEK: FASE 2 SELESAI (DESAIN LENGKAP) $\rightarrow$ MEMASUKI FASE 3 (IMPLEMENTASI KODE).**
> * **Tahap Desain & Analisis (SELESAI 100%)**: Seluruh dokumen SRS v1.0, Project Charter, 35 Use Case, 36 Activity Diagram, 24 Sequence Diagram, 1 Master BPMN, Class Diagram, ERD 12 tabel, dan DDL PostgreSQL `schema.sql` telah selesai dan terverifikasi.
> * **Tahap Implementasi Kode (BELUM DIBANGUN / 0%)**: Belum ada folder aplikasi back-end (Node.js/Express/NestJS), belum ada kode klien mobile/web (Flutter), belum ada migrasi database live, belum ada template web Guest Link, dan belum ada skrip otomatisasi testing.

### Peta Jalan Singkat untuk AI Penerus:
```mermaid
flowchart LR
    A["Desain & Analisis<br/>(SELESAI 100%)"] --> B["Setup Database & Backend Core<br/>(PRIORITAS 1: SPRINT 1)"]
    B --> C["Implementasi 7 Modul API REST<br/>(PRIORITAS 2: SPRINT 2-3)"]
    C --> D["Implementasi Frontend Flutter<br/>(PRIORITAS 3: SPRINT 3-5)"]
    D --> E["Guest Link Webview & Integrasi<br/>(PRIORITAS 4: SPRINT 5)"]
    E --> F["Pengujian QA, SUS & Deployment<br/>(PRIORITAS 5: SPRINT 6)"]

    style A fill:#d4edda,stroke:#28a745,stroke-width:2px;
    style B fill:#fff3cd,stroke:#ffc107,stroke-width:2px;
    style C fill:#fff3cd,stroke:#ffc107,stroke-width:2px;
    style D fill:#e2e3e5,stroke:#6c757d,stroke-width:1px;
    style E fill:#e2e3e5,stroke:#6c757d,stroke-width:1px;
    style F fill:#e2e3e5,stroke:#6c757d,stroke-width:1px;
```

---

## 🛠️ 4. PEDOMAN MEMULAI BAGI AI APAPUN
Jika Anda adalah agen AI yang ditugaskan untuk melanjutkan pekerjaan pada proyek ini:
1. **Langkah 1**: Baca [06_QUICKSTART_FOR_NEXT_AI.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/06_QUICKSTART_FOR_NEXT_AI.md) untuk memilih paket tugas aktif.
2. **Langkah 2**: Buka [02_PROJECT_STATUS_MATRIX.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/02_PROJECT_STATUS_MATRIX.md) untuk memverifikasi item mana yang berstatus `[ ] BELUM DIBANGUN`.
3. **Langkah 3**: Buka [05_INSTRUCTIONS_AND_SOP.md](file:///C:/Cloud/syncINISIATOR/file%20inisiator/AI%20manager/05_INSTRUCTIONS_AND_SOP.md) untuk mematuhi konvensi folder dan pola Clean Architecture.
4. **Langkah 4**: Setelah menyelesaikan kode atau modul, perbarui centang status pada `02_PROJECT_STATUS_MATRIX.md` dan cantumkan catatan perubahan (*changelog*).
