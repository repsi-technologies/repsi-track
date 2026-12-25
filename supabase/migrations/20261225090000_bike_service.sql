-- Service reminders per bike (ADR-033): what the rider changed from the usual
-- distances, and when each job was last done. Null: nothing changed.
-- Owner-only like the rest of the row (bikes_all_self).
alter table public.bikes
  add column service jsonb
  check (service is null
         or (jsonb_typeof(service) = 'object' and pg_column_size(service) <= 4000));
