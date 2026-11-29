export type BudgetAlertLevel = 'safe' | 'warning' | 'danger';

export function getBudgetAlertLevel(percentage: number): {
  level: BudgetAlertLevel;
  label: string;
  badgeClass: string;
} {
  if (percentage >= 100) {
    return { level: 'danger', label: 'Overbudget', badgeClass: 'badge-danger' };
  }
  if (percentage >= 80) {
    return { level: 'warning', label: 'Mendekati Limit (≥80%)', badgeClass: 'badge-warning' };
  }
  return { level: 'safe', label: 'Aman', badgeClass: 'badge-success' };
}

export type SplitMemberCalculation = {
  memberId: number;
  memberName: string;
  itemSubtotal: number;
  proportionalTax: number;
  proportionalDiscount: number;
  finalTotal: number;
};

export function calculateItemizedSplitBill(params: {
  members: { id: number; name: string }[];
  items: {
    id: number;
    price: number;
    quantity: number;
    assignments: { memberId: number; ratio: number }[];
  }[];
  taxAmount: number;
  discountAmount: number;
}): SplitMemberCalculation[] {
  const { members, items, taxAmount, discountAmount } = params;

  // 1. Calculate item subtotals for each member
  const memberSubtotals = new Map<number, number>();
  members.forEach(m => memberSubtotals.set(m.id, 0));

  let totalItemsSubtotal = 0;

  for (const item of items) {
    const itemTotal = item.price * item.quantity;
    totalItemsSubtotal += itemTotal;

    const assigned = item.assignments.filter(a => a.ratio > 0);
    const sumRatio = assigned.reduce((sum, a) => sum + a.ratio, 0);

    if (sumRatio > 0) {
      for (const a of assigned) {
        const portion = (itemTotal * a.ratio) / sumRatio;
        const current = memberSubtotals.get(a.memberId) || 0;
        memberSubtotals.set(a.memberId, current + portion);
      }
    }
  }

  // 2. Distribute tax and discount proportionally
  const results: SplitMemberCalculation[] = [];
  let calculatedGrandTotal = 0;

  members.forEach((m) => {
    const subtotal = memberSubtotals.get(m.id) || 0;
    const ratio = totalItemsSubtotal > 0 ? subtotal / totalItemsSubtotal : 1 / members.length;
    const tax = Math.round(taxAmount * ratio);
    const discount = Math.round(discountAmount * ratio);
    const finalTotal = Math.max(0, Math.round(subtotal + tax - discount));

    calculatedGrandTotal += finalTotal;

    results.push({
      memberId: m.id,
      memberName: m.name,
      itemSubtotal: Math.round(subtotal),
      proportionalTax: tax,
      proportionalDiscount: discount,
      finalTotal,
    });
  });

  // 3. Fix rounding gap by adjusting the first member (owner)
  const expectedGrandTotal = Math.max(0, totalItemsSubtotal + taxAmount - discountAmount);
  const diff = expectedGrandTotal - calculatedGrandTotal;
  if (diff !== 0 && results.length > 0) {
    results[0].finalTotal += diff;
  }

  return results;
}
