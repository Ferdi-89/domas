export type UserProfile = {
  id: string;
  name: string;
  email: string;
  created_at?: string;
  updated_at?: string;
};

export type Category = {
  id: number;
  user_id: string | null;
  name: string;
  type: 'income' | 'expense';
  icon?: string | null;
  color?: string | null;
  created_at?: string;
};

export type TransactionSource = 'manual' | 'shopping_list' | 'split_bill' | 'subscription';

export type Transaction = {
  id: number;
  user_id: string;
  category_id: number;
  type: 'income' | 'expense';
  amount: number;
  transaction_date: string;
  description: string | null;
  source: TransactionSource;
  reference_id?: string | null;
  created_at?: string;
  updated_at?: string;
  categories?: { name: string; icon?: string | null; color?: string | null } | null;
};

export type Budget = {
  id: number;
  user_id: string;
  category_id: number;
  limit_amount: number;
  month: number;
  year: number;
  created_at?: string;
  updated_at?: string;
  categories?: { name: string } | null;
  spent?: number;
  percentage?: number;
};

export type ShoppingItem = {
  id: number;
  shopping_list_id: number;
  name: string;
  estimated_price: number;
  actual_price: number | null;
  is_purchased: boolean;
  purchased_at: string | null;
  created_at?: string;
};

export type ShoppingList = {
  id: number;
  user_id: string;
  category_id: number;
  title: string;
  created_at?: string;
  updated_at?: string;
  categories?: { name: string } | null;
  items?: ShoppingItem[];
};

export type SplitBillMember = {
  id: number;
  split_bill_id: string;
  name: string;
  phone_number: string | null;
  amount_owed: number;
  is_paid: boolean;
  paid_at: string | null;
};

export type SplitBillItem = {
  id: number;
  split_bill_id: string;
  name: string;
  price: number;
  quantity: number;
  assignments?: {
    split_bill_member_id: number;
    split_ratio: number;
  }[];
};

export type SplitBill = {
  id: string;
  user_id: string;
  title: string;
  total_amount: number;
  tax_amount: number;
  discount_amount: number;
  guest_token: string;
  status: 'active' | 'settled';
  created_at?: string;
  settled_at?: string | null;
  members?: SplitBillMember[];
  items?: SplitBillItem[];
};

export type Subscription = {
  id: number;
  user_id: string;
  category_id: number;
  service_name: string;
  amount: number;
  billing_cycle: 'monthly' | 'yearly' | 'weekly';
  due_day: number;
  next_due_date: string;
  reminder_days_before: number;
  is_active: boolean;
  last_paid_at: string | null;
  created_at?: string;
  updated_at?: string;
  categories?: { name: string } | null;
};

export type GuestSplitBill = {
  id: string;
  title: string;
  total_amount: number;
  tax_amount: number;
  discount_amount: number;
  status: 'active' | 'settled';
  created_at: string;
  members: {
    name: string;
    amount_owed: number;
    is_paid: boolean;
  }[];
  items: {
    name: string;
    price: number;
    quantity: number;
  }[];
};
