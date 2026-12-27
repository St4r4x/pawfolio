-- A pet's album: the documents that say when they were taken. The others are papers, and stay
-- on its Documents page. Their name is what is written under the photo.
alter table public.documents
  add column taken_on date;
