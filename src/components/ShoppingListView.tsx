'use client';

import { useState, FormEvent } from 'react';
import { formatRupiah } from '@/lib/format';
import { ShoppingList, Category } from '@/types';

interface ShoppingListViewProps {
  shoppingLists: ShoppingList[];
  categories: Category[];
  busy: boolean;
  onCreateList: (title: string, categoryId: number) => Promise<void>;
  onAddItem: (listId: number, name: string, estimatedPrice: number) => Promise<void>;
  onMarkPurchased: (listId: number, itemId: number, categoryId: number, actualPrice: number, itemName: string) => Promise<void>;
  onDeleteItem: (itemId: number) => Promise<void>;
  onDeleteList: (listId: number) => Promise<void>;
}

export default function ShoppingListView({
  shoppingLists,
  categories,
  busy,
  onCreateList,
  onAddItem,
  onMarkPurchased,
  onDeleteItem,
  onDeleteList,
}: ShoppingListViewProps) {
  const expenseCategories = categories.filter(c => c.type === 'expense');

  // New list state
  const [listTitle, setListTitle] = useState('');
  const [listCategory, setListCategory] = useState(
    expenseCategories[0] ? String(expenseCategories[0].id) : ''
  );

  // New item state per list
  const [activeListId, setActiveListId] = useState<number | null>(null);
  const [itemName, setItemName] = useState('');
  const [itemEstPrice, setItemEstPrice] = useState('');

  // Mark purchased modal/prompt state
  const [purchasingItem, setPurchasingItem] = useState<{
    listId: number;
    itemId: number;
    categoryId: number;
    name: string;
    estimatedPrice: number;
  } | null>(null);
  const [actualPriceInput, setActualPriceInput] = useState('');

  const handleCreateList = async (e: FormEvent) => {
    e.preventDefault();
    if (!listTitle.trim() || !listCategory) return;
    await onCreateList(listTitle.trim(), Number(listCategory));
    setListTitle('');
  };

  const handleAddItem = async (listId: number, e: FormEvent) => {
    e.preventDefault();
    const est = Number(itemEstPrice);
    if (!itemName.trim() || !Number.isFinite(est) || est < 0) return;
    await onAddItem(listId, itemName.trim(), est);
    setItemName('');
    setItemEstPrice('');
    setActiveListId(null);
  };

  const handleConfirmPurchase = async (e: FormEvent) => {
    e.preventDefault();
    if (!purchasingItem) return;
    const price = Number(actualPriceInput);
    if (!Number.isFinite(price) || price <= 0) return;

    await onMarkPurchased(
      purchasingItem.listId,
      purchasingItem.itemId,
      purchasingItem.categoryId,
      price,
      purchasingItem.name
    );
    setPurchasingItem(null);
    setActualPriceInput('');
  };

  return (
    <div className="shopping-list-view">
      {/* Form Buat Daftar Belanja */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Buat Rencana Daftar Belanja</h2>
            <p className="muted">Susun barang yang ingin dibeli agar terencana dan tidak impulsif.</p>
          </div>
        </div>

        <form onSubmit={handleCreateList} className="form">
          <div className="grid">
            <label>
              Judul Daftar Belanja
              <input
                value={listTitle}
                onChange={e => setListTitle(e.target.value)}
                placeholder="misal: Belanja Bulanan Supermarket"
                required
              />
            </label>

            <label>
              Kategori Terkait
              <select
                value={listCategory}
                onChange={e => setListCategory(e.target.value)}
                required
              >
                {expenseCategories.map(c => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <button className="primary" disabled={busy} type="submit">
            {busy ? 'Menyimpan…' : 'Tambah Daftar Belanja'}
          </button>
        </form>
      </section>

      {/* Modal / Konfirmasi Harga Riil Pembelian */}
      {purchasingItem && (
        <div className="panel" style={{ border: '2px solid var(--green)', background: '#f6faf7' }}>
          <div className="panel-head">
            <div>
              <h2>Konfirmasi Pembelian: {purchasingItem.name}</h2>
              <p className="muted">
                Barang yang ditandai dibeli akan <strong>otomatis dicatat sebagai pengeluaran kas</strong> dan memotong sisa budget kategori.
              </p>
            </div>
            <button
              className="text-button btn-sm"
              onClick={() => setPurchasingItem(null)}
              type="button"
            >
              Batal
            </button>
          </div>

          <form onSubmit={handleConfirmPurchase} className="form">
            <label>
              Harga Beli Aktual (Rp)
              <input
                type="number"
                min="1"
                step="1"
                value={actualPriceInput}
                onChange={e => setActualPriceInput(e.target.value)}
                placeholder={`Estimasi: ${formatRupiah(purchasingItem.estimatedPrice)}`}
                required
                autoFocus
              />
            </label>
            <div style={{ display: 'flex', gap: '8px' }}>
              <button className="primary" disabled={busy} type="submit">
                ✓ Tandai Sudah Dibeli & Potong Budget
              </button>
              <button
                className="btn-secondary"
                onClick={() => setPurchasingItem(null)}
                type="button"
              >
                Batal
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Daftar Shopping Lists */}
      {shoppingLists.length ? (
        <div style={{ display: 'grid', gap: '16px' }}>
          {shoppingLists.map(list => {
            const items = list.items || [];
            const totalEst = items.reduce((acc, it) => acc + Number(it.estimated_price), 0);
            const totalActual = items
              .filter(it => it.is_purchased)
              .reduce((acc, it) => acc + Number(it.actual_price || 0), 0);

            return (
              <section key={list.id} className="panel">
                <div className="panel-head">
                  <div>
                    <h2>{list.title}</h2>
                    <p className="muted">
                      Kategori: <strong>{list.categories?.name}</strong> · Total Estimasi: {formatRupiah(totalEst)} · Realisasi: {formatRupiah(totalActual)}
                    </p>
                  </div>
                  <button
                    className="text-button danger btn-sm"
                    onClick={() => {
                      if (window.confirm(`Hapus daftar belanja "${list.title}"?`)) {
                        void onDeleteList(list.id);
                      }
                    }}
                    type="button"
                  >
                    Hapus Daftar
                  </button>
                </div>

                {/* Items List */}
                {items.length ? (
                  <ul className="list">
                    {items.map(item => (
                      <li key={item.id}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                          <input
                            type="checkbox"
                            checked={item.is_purchased}
                            disabled={item.is_purchased}
                            onChange={() => {
                              if (!item.is_purchased) {
                                setPurchasingItem({
                                  listId: list.id,
                                  itemId: item.id,
                                  categoryId: list.category_id,
                                  name: item.name,
                                  estimatedPrice: item.estimated_price,
                                });
                                setActualPriceInput(String(item.estimated_price || ''));
                              }
                            }}
                            style={{ width: '18px', height: '18px', cursor: item.is_purchased ? 'default' : 'pointer' }}
                          />
                          <div>
                            <strong style={{ textDecoration: item.is_purchased ? 'line-through' : 'none' }}>
                              {item.name}
                            </strong>
                            <small>
                              {item.is_purchased ? (
                                <span className="badge badge-success">✓ Dibeli: {formatRupiah(Number(item.actual_price))}</span>
                              ) : (
                                `Estimasi: ${formatRupiah(item.estimated_price)}`
                              )}
                            </small>
                          </div>
                        </div>

                        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                          <button
                            className="text-button danger btn-sm"
                            onClick={() => {
                              if (window.confirm(`Hapus barang "${item.name}"?`)) {
                                void onDeleteItem(item.id);
                              }
                            }}
                            type="button"
                          >
                            ✕
                          </button>
                        </div>
                      </li>
                    ))}
                  </ul>
                ) : (
                  <p className="muted">Belum ada barang di daftar belanja ini.</p>
                )}

                {/* Form Tambah Item */}
                {activeListId === list.id ? (
                  <form onSubmit={e => handleAddItem(list.id, e)} className="form" style={{ marginTop: '14px' }}>
                    <div className="grid">
                      <input
                        value={itemName}
                        onChange={e => setItemName(e.target.value)}
                        placeholder="Nama barang (misal: Minyak Goreng 2L)"
                        required
                        autoFocus
                      />
                      <input
                        type="number"
                        min="0"
                        step="500"
                        value={itemEstPrice}
                        onChange={e => setItemEstPrice(e.target.value)}
                        placeholder="Estimasi harga (Rp)"
                        required
                      />
                    </div>
                    <div style={{ display: 'flex', gap: '8px' }}>
                      <button className="primary btn-sm" disabled={busy} type="submit">
                        + Tambahkan Barang
                      </button>
                      <button
                        className="btn-secondary btn-sm"
                        onClick={() => setActiveListId(null)}
                        type="button"
                      >
                        Batal
                      </button>
                    </div>
                  </form>
                ) : (
                  <button
                    className="btn-secondary btn-sm"
                    style={{ marginTop: '12px' }}
                    onClick={() => {
                      setActiveListId(list.id);
                      setItemName('');
                      setItemEstPrice('');
                    }}
                    type="button"
                  >
                    + Tambah Barang Belanja
                  </button>
                )}
              </section>
            );
          })}
        </div>
      ) : (
        <div className="panel" style={{ textAlign: 'center' }}>
          <p className="muted">Belum ada daftar belanja. Buat daftar baru pada form di atas.</p>
        </div>
      )}
    </div>
  );
}
