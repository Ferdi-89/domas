'use client';

import { useState, FormEvent } from 'react';
import { formatRupiah, generateWhatsAppLink } from '@/lib/format';
import { SplitBill } from '@/types';

interface SplitBillViewProps {
  splitBills: SplitBill[];
  busy: boolean;
  onCreateBill: (data: {
    title: string;
    taxAmount: number;
    discountAmount: number;
    members: { name: string; phoneNumber?: string }[];
    items: { name: string; price: number; quantity: number }[];
  }) => Promise<void>;
  onConfirmPayment: (billId: string, memberId: number, memberName: string, amount: number) => Promise<void>;
  onSettleBill: (billId: string) => Promise<void>;
  onDeleteBill: (billId: string) => Promise<void>;
}

export default function SplitBillView({
  splitBills,
  busy,
  onCreateBill,
  onConfirmPayment,
  onSettleBill,
  onDeleteBill,
}: SplitBillViewProps) {
  const [showCreateForm, setShowCreateForm] = useState(false);

  // Form states for creating bill
  const [title, setTitle] = useState('');
  const [tax, setTax] = useState('');
  const [discount, setDiscount] = useState('');

  // Members input (at least 2 members)
  const [memberInputs, setMemberInputs] = useState<
    { name: string; phoneNumber: string }[]
  >([
    { name: 'Saya (Pembuat)', phoneNumber: '' },
    { name: '', phoneNumber: '' },
  ]);

  // Items input
  const [itemInputs, setItemInputs] = useState<
    { name: string; price: string; quantity: string }[]
  >([{ name: '', price: '', quantity: '1' }]);

  const handleAddMemberInput = () => {
    setMemberInputs(prev => [...prev, { name: '', phoneNumber: '' }]);
  };

  const handleRemoveMemberInput = (index: number) => {
    if (memberInputs.length <= 2) return;
    setMemberInputs(prev => prev.filter((_, i) => i !== index));
  };

  const handleAddItemInput = () => {
    setItemInputs(prev => [...prev, { name: '', price: '', quantity: '1' }]);
  };

  const handleRemoveItemInput = (index: number) => {
    if (itemInputs.length <= 1) return;
    setItemInputs(prev => prev.filter((_, i) => i !== index));
  };

  const handleCreateSubmit = async (e: FormEvent) => {
    e.preventDefault();
    const validMembers = memberInputs.filter(m => m.name.trim().length > 0);
    const validItems = itemInputs.filter(
      i => i.name.trim().length > 0 && Number(i.price) > 0 && Number(i.quantity) > 0
    );

    if (!title.trim()) return alert('Judul tagihan harus diisi.');
    if (validMembers.length < 2) return alert('Minimal harus ada 2 anggota patungan.');
    if (validItems.length === 0) return alert('Minimal harus ada 1 item menu patungan.');

    await onCreateBill({
      title: title.trim(),
      taxAmount: Number(tax) || 0,
      discountAmount: Number(discount) || 0,
      members: validMembers.map(m => ({
        name: m.name.trim(),
        phoneNumber: m.phoneNumber.trim() || undefined,
      })),
      items: validItems.map(i => ({
        name: i.name.trim(),
        price: Number(i.price),
        quantity: Number(i.quantity),
      })),
    });

    setTitle('');
    setTax('');
    setDiscount('');
    setMemberInputs([
      { name: 'Saya (Pembuat)', phoneNumber: '' },
      { name: '', phoneNumber: '' },
    ]);
    setItemInputs([{ name: '', price: '', quantity: '1' }]);
    setShowCreateForm(false);
  };

  const copyGuestLink = (guestToken: string) => {
    const url = `${window.location.origin}/guest/bill/${guestToken}`;
    navigator.clipboard.writeText(url);
    alert(`Tautan Guest Link berhasil disalin:\n${url}`);
  };

  return (
    <div className="split-bill-view">
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '14px' }}>
        <div>
          <h2>👥 Split Bill & Pelacakan Piutang</h2>
          <p className="muted">Bagi pengeluaran bersama secara adil, bagikan Guest Link, dan tagih via WhatsApp.</p>
        </div>
        <button
          className="primary"
          onClick={() => setShowCreateForm(!showCreateForm)}
          type="button"
        >
          {showCreateForm ? 'Tutup Form' : '+ Buat Sesi Split Bill'}
        </button>
      </div>

      {/* Form Buat Sesi Split Bill */}
      {showCreateForm && (
        <section className="panel" style={{ border: '2px solid var(--green)' }}>
          <div className="panel-head">
            <div>
              <h2>Form Sesi Patungan Baru</h2>
              <p className="muted">Masukkan judul, rincian item belanja/makanan, dan daftar teman patungan.</p>
            </div>
          </div>

          <form onSubmit={handleCreateSubmit} className="form">
            <label>
              Judul Patungan
              <input
                value={title}
                onChange={e => setTitle(e.target.value)}
                placeholder="misal: Makan Malam di Cafe Kito"
                required
              />
            </label>

            <div className="grid">
              <label>
                Total Pajak / Servis (Rp, opsional)
                <input
                  type="number"
                  min="0"
                  step="500"
                  value={tax}
                  onChange={e => setTax(e.target.value)}
                  placeholder="0"
                />
              </label>

              <label>
                Total Diskon / Promo (Rp, opsional)
                <input
                  type="number"
                  min="0"
                  step="500"
                  value={discount}
                  onChange={e => setDiscount(e.target.value)}
                  placeholder="0"
                />
              </label>
            </div>

            {/* Anggota */}
            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
                <span style={{ fontWeight: 600, fontSize: '0.92rem' }}>Daftar Rekan Patungan:</span>
                <button className="text-button btn-sm" onClick={handleAddMemberInput} type="button">
                  + Tambah Orang
                </button>
              </div>

              {memberInputs.map((m, idx) => (
                <div key={idx} className="grid" style={{ marginBottom: '8px' }}>
                  <input
                    value={m.name}
                    onChange={e => {
                      const val = e.target.value;
                      setMemberInputs(prev =>
                        prev.map((item, i) => (i === idx ? { ...item, name: val } : item))
                      );
                    }}
                    placeholder={`Nama Anggota #${idx + 1}`}
                    required
                  />
                  <div style={{ display: 'flex', gap: '6px' }}>
                    <input
                      type="tel"
                      value={m.phoneNumber}
                      onChange={e => {
                        const val = e.target.value;
                        setMemberInputs(prev =>
                          prev.map((item, i) => (i === idx ? { ...item, phoneNumber: val } : item))
                        );
                      }}
                      placeholder="No WhatsApp (08...)"
                    />
                    {memberInputs.length > 2 && (
                      <button
                        className="text-button danger btn-sm"
                        onClick={() => handleRemoveMemberInput(idx)}
                        type="button"
                      >
                        ✕
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>

            {/* Item Belanja / Menu */}
            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
                <span style={{ fontWeight: 600, fontSize: '0.92rem' }}>Item / Menu Pesanan:</span>
                <button className="text-button btn-sm" onClick={handleAddItemInput} type="button">
                  + Tambah Item
                </button>
              </div>

              {itemInputs.map((it, idx) => (
                <div key={idx} className="grid-3" style={{ marginBottom: '8px' }}>
                  <input
                    value={it.name}
                    onChange={e => {
                      const val = e.target.value;
                      setItemInputs(prev =>
                        prev.map((item, i) => (i === idx ? { ...item, name: val } : item))
                      );
                    }}
                    placeholder="Nama item"
                    required
                  />
                  <input
                    type="number"
                    min="1"
                    step="500"
                    value={it.price}
                    onChange={e => {
                      const val = e.target.value;
                      setItemInputs(prev =>
                        prev.map((item, i) => (i === idx ? { ...item, price: val } : item))
                      );
                    }}
                    placeholder="Harga Satuan (Rp)"
                    required
                  />
                  <div style={{ display: 'flex', gap: '6px' }}>
                    <input
                      type="number"
                      min="1"
                      value={it.quantity}
                      onChange={e => {
                        const val = e.target.value;
                        setItemInputs(prev =>
                          prev.map((item, i) => (i === idx ? { ...item, quantity: val } : item))
                        );
                      }}
                      placeholder="Qty"
                      required
                    />
                    {itemInputs.length > 1 && (
                      <button
                        className="text-button danger btn-sm"
                        onClick={() => handleRemoveItemInput(idx)}
                        type="button"
                      >
                        ✕
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>

            <div style={{ display: 'flex', gap: '8px', marginTop: '12px' }}>
              <button className="primary" disabled={busy} type="submit">
                {busy ? 'Menyimpan…' : '✓ Buat & Hitung Tagihan Patungan'}
              </button>
              <button
                className="btn-secondary"
                onClick={() => setShowCreateForm(false)}
                type="button"
              >
                Batal
              </button>
            </div>
          </form>
        </section>
      )}

      {/* Daftar Sesi Split Bill yang Tersimpan */}
      {splitBills.length ? (
        <div style={{ display: 'grid', gap: '16px' }}>
          {splitBills.map(bill => {
            const members = bill.members || [];
            const paidCount = members.filter(m => m.is_paid).length;
            const isAllPaid = members.length > 0 && paidCount === members.length;
            const guestUrl = typeof window !== 'undefined'
              ? `${window.location.origin}/guest/bill/${bill.guest_token}`
              : '';

            return (
              <section key={bill.id} className="panel">
                <div className="panel-head">
                  <div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                      <h2>{bill.title}</h2>
                      <span className={`badge ${bill.status === 'settled' ? 'badge-success' : 'badge-warning'}`}>
                        {bill.status === 'settled' ? '✓ Lunas & Selesai' : 'Aktif (Piutang)'}
                      </span>
                    </div>
                    <p className="muted">
                      Total: <strong>{formatRupiah(bill.total_amount)}</strong> · Terbayar:{' '}
                      <strong>{paidCount} / {members.length} anggota</strong>
                    </p>
                  </div>

                  <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                    <button
                      className="btn-secondary btn-sm"
                      onClick={() => copyGuestLink(bill.guest_token)}
                      type="button"
                    >
                      🔗 Salin Guest Link
                    </button>
                    {bill.status === 'active' && isAllPaid && (
                      <button
                        className="primary btn-sm"
                        onClick={() => void onSettleBill(bill.id)}
                        type="button"
                      >
                        ✓ Tandai Selesai
                      </button>
                    )}
                    <button
                      className="text-button danger btn-sm"
                      onClick={() => {
                        if (window.confirm(`Hapus sesi patungan "${bill.title}"?`)) {
                          void onDeleteBill(bill.id);
                        }
                      }}
                      type="button"
                    >
                      Hapus
                    </button>
                  </div>
                </div>

                {/* Rincian Anggota & Tagihan */}
                <ul className="list">
                  {members.map(member => (
                    <li key={member.id}>
                      <div>
                        <strong>{member.name}</strong>
                        <small>
                          {member.phone_number ? `WhatsApp: ${member.phone_number}` : 'Tanpa nomor HP'} · Bagian: {formatRupiah(member.amount_owed)}
                        </small>
                      </div>

                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        {member.is_paid ? (
                          <span className="badge badge-success">✓ Sudah Lunas</span>
                        ) : (
                          <>
                            {member.phone_number && (
                              <a
                                href={generateWhatsAppLink(
                                  member.phone_number,
                                  member.name,
                                  bill.title,
                                  member.amount_owed,
                                  guestUrl
                                )}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="btn-wa"
                              >
                                💬 Tagih via WA
                              </a>
                            )}
                            <button
                              className="btn-secondary btn-sm"
                              disabled={busy}
                              onClick={() => {
                                if (window.confirm(`Konfirmasi pelunasan untuk ${member.name} sebesar ${formatRupiah(member.amount_owed)}? Pembayaran ini akan dicatat otomatis sebagai pemasukan kas.`)) {
                                  void onConfirmPayment(bill.id, member.id, member.name, member.amount_owed);
                                }
                              }}
                              type="button"
                            >
                              ✓ Konfirmasi Lunas
                            </button>
                          </>
                        )}
                      </div>
                    </li>
                  ))}
                </ul>
              </section>
            );
          })}
        </div>
      ) : (
        <div className="panel" style={{ textAlign: 'center' }}>
          <p className="muted">
            Belum ada sesi Split Bill. Klik tombol <strong>+ Buat Sesi Split Bill</strong> di atas untuk membagi pengeluaran dengan teman.
          </p>
        </div>
      )}
    </div>
  );
}
