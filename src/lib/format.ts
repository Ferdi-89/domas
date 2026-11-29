export function formatRupiah(amount: number): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(amount || 0);
}

export function formatDate(dateString: string): string {
  if (!dateString) return '-';
  try {
    const date = new Date(dateString);
    return date.toLocaleDateString('id-ID', {
      day: 'numeric',
      month: 'short',
      year: 'numeric',
    });
  } catch {
    return dateString;
  }
}

export function formatDateShort(dateString: string): string {
  if (!dateString) return '-';
  try {
    const date = new Date(dateString);
    return date.toLocaleDateString('id-ID', {
      day: 'numeric',
      month: 'short',
    });
  } catch {
    return dateString;
  }
}

export function generateWhatsAppLink(
  phoneNumber: string,
  memberName: string,
  billTitle: string,
  amountOwed: number,
  guestLink: string
): string {
  let cleanPhone = phoneNumber.replace(/[^0-9]/g, '');
  if (cleanPhone.startsWith('0')) {
    cleanPhone = '62' + cleanPhone.slice(1);
  }

  const message = `Halo ${memberName}, ini rincian patungan untuk *"${billTitle}"*:\n\n` +
    `Total bagian kamu: *${formatRupiah(amountOwed)}*\n\n` +
    `Rincian lengkap item dan kalkulasi bisa dicek di tautan berikut:\n${guestLink}\n\n` +
    `Terima kasih ya! 😊`;

  return `https://wa.me/${cleanPhone}?text=${encodeURIComponent(message)}`;
}
