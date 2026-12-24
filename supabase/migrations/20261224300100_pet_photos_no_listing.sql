-- The bucket is public: a photo opens with its link, whatever the policies say.
-- This one only added the right to list everyone's photos, which nobody needs.
-- Owners keep theirs, through "pet_photos_owner_all".
drop policy "pet_photos_public_read" on storage.objects;
