# Firestore Data Model — DOMAS (`domas-0110`)

Mapping of the Data Connect–style schema (`type X @table(name: "...")`) onto the
Cloud Firestore collections actually written by the Flutter repositories in
`lib/features/**/data/firestore_*.dart`. **No schema change was needed**:
every type already has a matching collection with the same field set
(camelCase relations become snake_case `*_id` fields).

## Conversion rules

| Schema syntax | Firestore representation |
|---|---|
| `@table(name: "accounts")` | Collection `accounts` (all 13 names verbatim) |
| `user: User!`, `category: Category!`, `account: Account` … | `user_id` / `category_id` / `account_id` holding the target **document id** (`user_id` = Firebase Auth UID; account/category/budget ids are numeric-string doc ids; `split_bills` uses an auto-id) |
| `String!` / `Float!` / `Int!` / `Boolean!` | `String` / `number` / `int` / `bool` (Firestore is schemaless — requiredness is enforced by the repositories) |
| `Timestamp! @default(expr: "request.time")` | ISO-8601 string in `created_at` / `updated_at`, set by the client at write time (parsers also accept a native `Timestamp`) |
| `Date!` | `"yyyy-MM-dd"` string (`transaction_date`, `next_due_date`) |
| `UUID! @default(expr: "uuidV4()")` (`guestToken`) | Client-generated string in `guest_token` |
| `@default(value: …)` | Default applied in repository/domain constructors, not by the database |
| Optional field (no `!`) | Written as the value or explicit `null` |
| Foreign-key cascade / atomic RPC | App-side `WriteBatch` (e.g. split-bill create/delete cascade) and `runTransaction` (balance + budget side effects) |

## Per-collection fields

| Collection | Fields (Firestore names) |
|---|---|
| `users` (`{uid}`) | `id` (= uid), `name`, `email`, `created_at`, `updated_at` |
| `categories` | `user_id` (nullable, see Deviations), `name`, `type`, `icon`, `color`, `created_at` |
| `accounts` | `user_id`, `name`, `type`, `account_number`, `balance`, `minimum_threshold`, `is_active`, `created_at`, `updated_at` |
| `account_transfers` | `user_id`, `from_account_id`, `to_account_id`, `amount`, `note`, `transferred_at`, `created_at` |
| `budgets` | `user_id`, `name`, `category_id` (nullable), `limit_amount`, `month`, `year`, `created_at`, `updated_at` |
| `transactions` | `user_id`, `category_id`, `account_id`, `budget_id`, `type`, `amount`, `transaction_date`, `description`, `source` (default `manual`), `reference_id`, `created_at`, `updated_at` |
| `shopping_lists` | `user_id`, `category_id`, `account_id`, `budget_id`, `title`, `created_at`, `updated_at` |
| `shopping_items` | `shopping_list_id`, `user_id`, `name`, `estimated_price`, `actual_price`, `is_purchased`, `purchased_at`, `created_at`, `updated_at` |
| `split_bills` | `user_id`, `account_id`, `title`, `total_amount`, `tax_amount`, `discount_amount`, `guest_token`, `status` (default `active`), `payment_info`, `created_at`, `settled_at` |
| `split_bill_members` | `user_id`*, `split_bill_id`*, `name`, `phone_number`, `amount_owed`, `is_paid`, `paid_at` |
| `split_bill_items` | `user_id`*, `split_bill_id`*, `name`, `price`, `quantity` |
| `split_bill_item_assignments` | `user_id`*, `split_bill_item_id`, `split_bill_member_id`, `split_ratio` |
| `subscriptions` | `user_id`, `category_id`, `account_id`, `service_name`, `amount`, `billing_cycle` (default `monthly`), `due_day`, `next_due_date`, `reminder_days_before`, `is_active`, `last_paid_at`, `created_at`, `updated_at` |

## Deviations from the schema (intentional)

1. **System categories** — schema says `user: User!`, but Firestore allows
   `user_id == null`/absent for seeded system categories; any signed-in user
   may read them (`firestore.rules:37-49`), only the owner may write/delete.
2. **Denormalized owner fields (`*`)** — in the schema, members/items/
   assignments reach the owner via `splitBill → user`. Firestore rules and
   `where('user_id', …)` queries need the owner on the document itself, so
   `split_bill_members`, `split_bill_items`, and `split_bill_item_assignments`
   also store `user_id`; members/items additionally store `split_bill_id`
   (denormalized FK) so guest access can be checked with one `get()` in rules.
   Assignments deliberately have **no** `split_bill_id` (only item/member ids).
3. **`users.id`** — redundant copy of the document id (the Auth UID), kept for
   compatibility with the domain model.
4. **No timestamps where the schema has none** — `split_bills` has no
   `updated_at`; members/items/assignments have no timestamps at all.
5. **String enums** — `type`, `status`, `billing_cycle`, `source` are stored as
   their string `dbValue`s, matching the schema's `String!`.

## Security rules & indexes coverage

- `firestore.rules` matches **all 13 collections**: `users/{uid}` owner-only;
  `categories` system-read exception; `ownerOnly()` (via `user_id`) for
  accounts, account_transfers, transactions, budgets, shopping_lists,
  shopping_items, split_bill_item_assignments, subscriptions; guest-token
  public read for `split_bills`, `split_bill_members`, `split_bill_items`.
- `firestore.indexes.json` already covers the only composite queries:
  `budgets (user_id, year, month)` and
  `split_bill_item_assignments (user_id, split_bill_item_id)`.
  Everything else is a single-field equality query (automatic indexes) with
  client-side filtering/sorting, so **no new indexes are required**.

> Deployment still pending Firebase CLI login:
> `firebase deploy --only auth,firestore:rules,firestore:indexes`
> (providers Email/Password + Google are declared in `firebase.json`).
