-- Optional profile-photo data for SkyPro.
-- Apply once after reviewing the existing profile data access.
alter table public.profiles
  add column if not exists avatar_data text
  check (avatar_data is null or char_length(avatar_data) <= 350000);
