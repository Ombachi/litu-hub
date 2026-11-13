-- KRA receipt fields (apply when the backend is available)
ALTER TABLE public.institutions
  ADD COLUMN IF NOT EXISTS kra_pin text CHECK (kra_pin IS NULL OR kra_pin ~ '^[AP][0-9]{9}[A-Z]$'),
  ADD COLUMN IF NOT EXISTS vat_rate numeric(5,2) NOT NULL DEFAULT 0 CHECK (vat_rate IN (0, 16)),
  ADD COLUMN IF NOT EXISTS address text,
  ADD COLUMN IF NOT EXISTS phone text,
  ADD COLUMN IF NOT EXISTS contact_email text;
ALTER TABLE public.payments ADD COLUMN IF NOT EXISTS etims_invoice_no text;
