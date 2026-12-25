-- Files. The first folder is always the farm, and only its members get in.
--
--   photos/<farm_id>/<animal_id>/<photo_id>.jpg
--   calibration/<farm_id>/<weighing_id>/<file>

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('photos', 'photos', false, 5 * 1024 * 1024, array['image/jpeg']),
  -- Photo, depth and measurements of an animal that was also on the scales.
  ('calibration', 'calibration', false, 20 * 1024 * 1024, null);

create policy farm_files_read on storage.objects for select to authenticated
  using (
    bucket_id in ('photos', 'calibration')
    and split_part(name, '/', 1) in (select private.my_farms()::text)
  );

-- No policies for update and delete: a photo is never edited, only marked as
-- deleted in public.photos.
create policy farm_files_add on storage.objects for insert to authenticated
  with check (
    split_part(name, '/', 1) in (select private.my_farms()::text)
    and case bucket_id
      when 'photos' then name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$'
      when 'calibration' then name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[^/]+$'
      else false
    end
  );
