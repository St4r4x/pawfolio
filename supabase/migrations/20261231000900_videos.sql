-- A short video in a pet's journal: a limp or a cough shows better than it is told, and rarely
-- happens in front of the vet. Kept with the documents, under the same limit of 10 MB: the app
-- cuts it at half a minute and makes it lighter first. A small picture of it is next to it, under
-- the same name.
update storage.buckets
set allowed_mime_types = array['image/jpeg', 'image/png', 'application/pdf', 'video/mp4']
where id = 'pet-documents';
