# Pilip

Соціальна мережа для нашого класу.

## MVP

- Next.js і React інтерфейс профілю.
- Supabase Auth із анонімним входом без email.
- Таблиця `profiles` із RLS і обмеженням доступних для редагування полів.
- Groq через Supabase Edge Function `profile-assistant`.
- AI повертає пропозицію змін, а користувач окремо підтверджує збереження.

## Supabase

1. Виконайте `supabase/migrations/001_profiles.sql` у SQL Editor проєкту Supabase.
2. Увімкніть **Anonymous sign-ins** у Authentication → Sign In / Providers.
3. Додайте у Supabase Edge Functions Secrets:
   - `GROQ_API_KEY` — API key із Groq Console;
   - `GROQ_MODEL` — назва моделі з вашого акаунта Groq.
4. Розгорніть функцію:

   ```bash
   supabase functions deploy profile-assistant
   ```

## Next.js

Додайте у `.env.local`:

- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` або `NEXT_PUBLIC_SUPABASE_ANON_KEY`

Потім:

```bash
npm install
npm run dev
```

Перевірки:

```bash
npm run typecheck
npm run lint
npm run build
```

API-ключі не додавайте в Git і не надсилайте у чат.
